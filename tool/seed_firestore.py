#!/usr/bin/env python3
"""Seeds all 20 Cloud Firestore collections for Tariq Medical Store (`tariq-medical-store`).

Usage:
  python tool/seed_firestore.py          # Seeds all 20 collections with real demo documents
  python tool/seed_firestore.py --check  # Checks connection & current document counts only
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sys
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

PROJECT_ID = "tariq-medical-store"
WEB_API_KEY = "AIzaSyCSIEDdANsxZuIYnbJ5KcIbhO8Z9oGE67o"
FIRESTORE_BASE = (
    f"https://firestore.googleapis.com/v1/projects/{PROJECT_ID}"
    "/databases/(default)/documents"
)

ALL_COLLECTIONS = [
    "store_settings",
    "users",
    "categories",
    "medicines",
    "batches",
    "stock_adjustments",
    "sales",
    "held_bills",
    "sale_returns",
    "suppliers",
    "supplier_ledger",
    "purchase_orders",
    "purchase_returns",
    "doctors",
    "prescriptions",
    "controlled_drug_entries",
    "cash_registers",
    "expenses",
    "daily_closings",
    "activity_logs",
]


def to_fs_value(value: Any) -> dict[str, Any]:
    if value is None:
        return {"nullValue": None}
    if isinstance(value, bool):
        return {"booleanValue": value}
    if isinstance(value, int):
        return {"integerValue": str(value)}
    if isinstance(value, float):
        return {"doubleValue": value}
    if isinstance(value, dt.datetime):
        iso = value.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")
        return {"timestampValue": iso}
    if isinstance(value, str):
        return {"stringValue": value}
    if isinstance(value, list):
        return {"arrayValue": {"values": [to_fs_value(v) for v in value]}}
    if isinstance(value, dict):
        return {
            "mapValue": {
                "fields": {str(k): to_fs_value(v) for k, v in value.items()}
            }
        }
    return {"stringValue": str(value)}


def to_fs_document(data: dict[str, Any]) -> dict[str, Any]:
    return {"fields": {str(k): to_fs_value(v) for k, v in data.items()}}


def try_anonymous_auth() -> tuple[str | None, str | None]:
    url = f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={WEB_API_KEY}"
    req = urllib.request.Request(
        url,
        data=json.dumps({"returnSecureToken": True}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            payload = json.loads(resp.read().decode())
            return payload.get("idToken"), None
    except urllib.error.HTTPError as err:
        return None, f"{err.code}: {err.read().decode()}"
    except Exception as err:  # noqa: BLE001
        return None, str(err)


def upsert_document(
    collection: str, doc_id: str, data: dict[str, Any], token: str | None
) -> tuple[bool, str]:
    encoded_col = urllib.parse.quote(collection, safe="")
    encoded_id = urllib.parse.quote(doc_id, safe="")
    url = f"{FIRESTORE_BASE}/{encoded_col}/{encoded_id}"
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"

    body = json.dumps(to_fs_document(data)).encode()
    req = urllib.request.Request(url, data=body, headers=headers, method="PATCH")
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            return resp.status in (200, 201), "OK"
    except urllib.error.HTTPError as err:
        return False, f"HTTP {err.code}: {err.read().decode()}"
    except Exception as err:  # noqa: BLE001
        return False, str(err)


def commit_batch(
    writes_list: list[tuple[str, str, dict[str, Any]]], token: str | None
) -> tuple[bool, str]:
    url = f"{FIRESTORE_BASE}:commit"
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"

    writes = []
    for collection, doc_id, data in writes_list:
        name = (
            f"projects/{PROJECT_ID}/databases/(default)/documents/"
            f"{collection}/{doc_id}"
        )
        doc = to_fs_document(data)
        doc["name"] = name
        writes.append({"update": doc})

    body = json.dumps({"writes": writes}).encode()
    req = urllib.request.Request(url, data=body, headers=headers, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return resp.status == 200, "OK"
    except urllib.error.HTTPError as err:
        return False, f"HTTP {err.code}: {err.read().decode()}"
    except Exception as err:  # noqa: BLE001
        return False, str(err)


def count_collection(collection: str, token: str | None) -> tuple[int | None, str]:
    encoded_col = urllib.parse.quote(collection, safe="")
    url = f"{FIRESTORE_BASE}/{encoded_col}?pageSize=100"
    headers = {"Authorization": f"Bearer {token}"} if token else {}
    req = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            payload = json.loads(resp.read().decode())
            docs = payload.get("documents", [])
            return len(docs), "OK"
    except urllib.error.HTTPError as err:
        return None, f"HTTP {err.code}: {err.read().decode()}"
    except Exception as err:  # noqa: BLE001
        return None, str(err)


def build_seed_data() -> dict[str, list[tuple[str, dict[str, Any]]]]:
    now = dt.datetime.now(dt.timezone.utc)

    return {
        "store_settings": [
            (
                "config",
                {
                    "storeName": "Tariq Medical Store",
                    "address": "Main Bazaar, Hujra Shah Muqeem",
                    "phone": "0300-1234567",
                    "receiptFooter": "Get well soon! Check medicine expiry before leaving.",
                    "nearExpiryDays": 30,
                    "autoLogoutMinutes": 10,
                    "isFirstRunCompleted": True,
                },
            ),
        ],
        "users": [
            (
                "owner-1",
                {
                    "id": "owner-1",
                    "name": "Tariq Mahmood",
                    "username": "owner",
                    "password": "123",
                    "role": "owner",
                    "phone": "0300-1234567",
                    "isActive": True,
                    "recoveryCode": "TMS9-HSM2-2026",
                },
            ),
            (
                "staff-2",
                {
                    "id": "staff-2",
                    "name": "Ali Raza",
                    "username": "ali",
                    "password": "123",
                    "role": "staff",
                    "phone": "0304-9876543",
                    "isActive": True,
                    "recoveryCode": "",
                },
            ),
            (
                "staff-3",
                {
                    "id": "staff-3",
                    "name": "Usman Ghani",
                    "username": "usman",
                    "password": "123",
                    "role": "staff",
                    "phone": "0308-1122334",
                    "isActive": True,
                    "recoveryCode": "",
                },
            ),
        ],
        "categories": [
            (
                "cat-1",
                {
                    "id": "cat-1",
                    "name": "Analgesics & Pain Relief",
                    "description": "Pain and fever management medicines",
                },
            ),
            (
                "cat-2",
                {
                    "id": "cat-2",
                    "name": "Antibiotics",
                    "description": "Broad and narrow spectrum antibacterial medicines",
                },
            ),
            (
                "cat-3",
                {
                    "id": "cat-3",
                    "name": "Gastrointestinal",
                    "description": "Stomach, antacid and digestive treatments",
                },
            ),
            (
                "cat-4",
                {
                    "id": "cat-4",
                    "name": "Cardiovascular",
                    "description": "Blood pressure and heart medications",
                },
            ),
            (
                "cat-5",
                {
                    "id": "cat-5",
                    "name": "Respiratory & Cough",
                    "description": "Syrups, inhalers, and cold medications",
                },
            ),
            (
                "cat-6",
                {
                    "id": "cat-6",
                    "name": "Sedatives & Controlled",
                    "description": "Schedule / Controlled drugs requiring Rx",
                },
            ),
            (
                "cat-7",
                {
                    "id": "cat-7",
                    "name": "Vitamins & Minerals",
                    "description": "Supplements and multivitamins",
                },
            ),
            (
                "cat-8",
                {
                    "id": "cat-8",
                    "name": "Topical & Creams",
                    "description": "Skin ointments and external care",
                },
            ),
        ],
        "medicines": [
            ("med-1", {"id": "med-1", "name": "Panadol 500mg", "genericName": "Paracetamol", "categoryId": "cat-1", "company": "GSK Pakistan", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 40.0, "loosePrice": 4.0, "minimumStockPacks": 20, "barcode": "896400010011", "isControlled": False, "isLooseEnabled": True}),
            ("med-2", {"id": "med-2", "name": "Panadol Extra", "genericName": "Paracetamol + Caffeine", "categoryId": "cat-1", "company": "GSK Pakistan", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 60.0, "loosePrice": 6.0, "minimumStockPacks": 15, "barcode": "896400010028", "isControlled": False, "isLooseEnabled": True}),
            ("med-3", {"id": "med-3", "name": "Calpol 120mg Syrup", "genericName": "Paracetamol", "categoryId": "cat-1", "company": "GSK Pakistan", "form": "syrup", "packType": "bottle", "unitsPerPack": 1, "salePrice": 110.0, "loosePrice": 110.0, "minimumStockPacks": 10, "barcode": "896400010035", "isControlled": False, "isLooseEnabled": False}),
            ("med-4", {"id": "med-4", "name": "Augmentin 625mg", "genericName": "Amoxicillin + Clavulanic Acid", "categoryId": "cat-2", "company": "GSK Pakistan", "form": "tablet", "packType": "strip", "unitsPerPack": 6, "salePrice": 280.0, "loosePrice": 50.0, "minimumStockPacks": 10, "barcode": "896400020010", "isControlled": False, "isLooseEnabled": True}),
            ("med-5", {"id": "med-5", "name": "Augmentin DS 156mg Susp", "genericName": "Amoxicillin + Clavulanic Acid", "categoryId": "cat-2", "company": "GSK Pakistan", "form": "syrup", "packType": "bottle", "unitsPerPack": 1, "salePrice": 220.0, "loosePrice": 220.0, "minimumStockPacks": 8, "barcode": "896400020027", "isControlled": False, "isLooseEnabled": False}),
            ("med-6", {"id": "med-6", "name": "Brufen 400mg", "genericName": "Ibuprofen", "categoryId": "cat-1", "company": "Abbott Laboratories", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 55.0, "loosePrice": 6.0, "minimumStockPacks": 25, "barcode": "896400030019", "isControlled": False, "isLooseEnabled": True}),
            ("med-7", {"id": "med-7", "name": "Flagyl 400mg", "genericName": "Metronidazole", "categoryId": "cat-3", "company": "Sanofi-Aventis", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 45.0, "loosePrice": 5.0, "minimumStockPacks": 20, "barcode": "896400040018", "isControlled": False, "isLooseEnabled": True}),
            ("med-8", {"id": "med-8", "name": "Disprin 300mg", "genericName": "Aspirin", "categoryId": "cat-1", "company": "Reckitt Benckiser", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 35.0, "loosePrice": 4.0, "minimumStockPacks": 20, "barcode": "896400050017", "isControlled": False, "isLooseEnabled": True}),
            ("med-9", {"id": "med-9", "name": "Rizek 20mg", "genericName": "Omeprazole", "categoryId": "cat-3", "company": "Getz Pharma", "form": "capsule", "packType": "strip", "unitsPerPack": 14, "salePrice": 320.0, "loosePrice": 24.0, "minimumStockPacks": 15, "barcode": "896400060016", "isControlled": False, "isLooseEnabled": True}),
            ("med-10", {"id": "med-10", "name": "Lexotanil 3mg", "genericName": "Bromazepam", "categoryId": "cat-6", "company": "Martin Dow", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 195.0, "loosePrice": 20.0, "minimumStockPacks": 10, "barcode": "896400070015", "isControlled": True, "isLooseEnabled": True}),
            ("med-11", {"id": "med-11", "name": "Rivotril 2mg", "genericName": "Clonazepam", "categoryId": "cat-6", "company": "Martin Dow", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 240.0, "loosePrice": 25.0, "minimumStockPacks": 8, "barcode": "896400080014", "isControlled": True, "isLooseEnabled": True}),
            ("med-12", {"id": "med-12", "name": "Surbex Z", "genericName": "Multivitamins + Zinc", "categoryId": "cat-7", "company": "Abbott Laboratories", "form": "tablet", "packType": "bottle", "unitsPerPack": 30, "salePrice": 380.0, "loosePrice": 15.0, "minimumStockPacks": 12, "barcode": "896400090013", "isControlled": False, "isLooseEnabled": False}),
            ("med-13", {"id": "med-13", "name": "Arinac Forte", "genericName": "Ibuprofen + Pseudoephedrine", "categoryId": "cat-5", "company": "Abbott Laboratories", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 120.0, "loosePrice": 13.0, "minimumStockPacks": 10, "barcode": "896400100019", "isControlled": False, "isLooseEnabled": True}),
            ("med-14", {"id": "med-14", "name": "Polyfax Skin Ointment", "genericName": "Polymyxin B + Bacitracin", "categoryId": "cat-8", "company": "GSK Pakistan", "form": "cream", "packType": "tube", "unitsPerPack": 1, "salePrice": 95.0, "loosePrice": 95.0, "minimumStockPacks": 10, "barcode": "896400110018", "isControlled": False, "isLooseEnabled": False}),
            ("med-15", {"id": "med-15", "name": "Loprin 75mg", "genericName": "Aspirin", "categoryId": "cat-4", "company": "Highnoon Laboratories", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 42.0, "loosePrice": 5.0, "minimumStockPacks": 15, "barcode": "896400120017", "isControlled": False, "isLooseEnabled": True}),
            ("med-16", {"id": "med-16", "name": "Amoxil 500mg", "genericName": "Amoxicillin", "categoryId": "cat-2", "company": "GSK Pakistan", "form": "capsule", "packType": "strip", "unitsPerPack": 10, "salePrice": 160.0, "loosePrice": 18.0, "minimumStockPacks": 10, "barcode": "896400130016", "isControlled": False, "isLooseEnabled": True}),
            ("med-17", {"id": "med-17", "name": "Gravinate 50mg", "genericName": "Dimenhydrinate", "categoryId": "cat-3", "company": "Searle Pakistan", "form": "tablet", "packType": "strip", "unitsPerPack": 10, "salePrice": 50.0, "loosePrice": 5.0, "minimumStockPacks": 15, "barcode": "896400140015", "isControlled": False, "isLooseEnabled": True}),
        ],
        "batches": [
            ("bat-1", {"id": "bat-1", "medicineId": "med-1", "batchNumber": "B-2401", "expiryDate": now + dt.timedelta(days=90), "quantityUnits": 250, "purchasePrice": 32.0}),
            ("bat-2", {"id": "bat-2", "medicineId": "med-1", "batchNumber": "B-2402", "expiryDate": now + dt.timedelta(days=360), "quantityUnits": 400, "purchasePrice": 32.0}),
            ("bat-3", {"id": "bat-3", "medicineId": "med-2", "batchNumber": "PE-981", "expiryDate": now + dt.timedelta(days=300), "quantityUnits": 300, "purchasePrice": 48.0}),
            ("bat-4", {"id": "bat-4", "medicineId": "med-3", "batchNumber": "CAL-11", "expiryDate": now + dt.timedelta(days=240), "quantityUnits": 35, "purchasePrice": 88.0}),
            ("bat-5", {"id": "bat-5", "medicineId": "med-4", "batchNumber": "AUG-625", "expiryDate": now + dt.timedelta(days=420), "quantityUnits": 120, "purchasePrice": 230.0}),
            ("bat-6", {"id": "bat-6", "medicineId": "med-5", "batchNumber": "AUG-DS", "expiryDate": now + dt.timedelta(days=180), "quantityUnits": 25, "purchasePrice": 175.0}),
            ("bat-7", {"id": "bat-7", "medicineId": "med-6", "batchNumber": "BR-400", "expiryDate": now + dt.timedelta(days=400), "quantityUnits": 500, "purchasePrice": 42.0}),
            ("bat-8", {"id": "bat-8", "medicineId": "med-7", "batchNumber": "FL-400", "expiryDate": now + dt.timedelta(days=310), "quantityUnits": 350, "purchasePrice": 34.0}),
            ("bat-9", {"id": "bat-9", "medicineId": "med-8", "batchNumber": "DSP-09", "expiryDate": now + dt.timedelta(days=200), "quantityUnits": 60, "purchasePrice": 26.0}),
            ("bat-10", {"id": "bat-10", "medicineId": "med-9", "batchNumber": "RZ-20", "expiryDate": now + dt.timedelta(days=250), "quantityUnits": 42, "purchasePrice": 260.0}),
            ("bat-11", {"id": "bat-11", "medicineId": "med-10", "batchNumber": "LEX-301", "expiryDate": now + dt.timedelta(days=290), "quantityUnits": 150, "purchasePrice": 155.0}),
            ("bat-12", {"id": "bat-12", "medicineId": "med-11", "batchNumber": "RIV-202", "expiryDate": now + dt.timedelta(days=340), "quantityUnits": 120, "purchasePrice": 190.0}),
            ("bat-13", {"id": "bat-13", "medicineId": "med-12", "batchNumber": "SBX-77", "expiryDate": now + dt.timedelta(days=500), "quantityUnits": 40, "purchasePrice": 300.0}),
            ("bat-14", {"id": "bat-14", "medicineId": "med-13", "batchNumber": "ARN-12", "expiryDate": now + dt.timedelta(days=12), "quantityUnits": 90, "purchasePrice": 92.0}),
            ("bat-15", {"id": "bat-15", "medicineId": "med-14", "batchNumber": "PFX-5", "expiryDate": now + dt.timedelta(days=280), "quantityUnits": 25, "purchasePrice": 72.0}),
            ("bat-16", {"id": "bat-16", "medicineId": "med-15", "batchNumber": "LOP-01", "expiryDate": now + dt.timedelta(days=150), "quantityUnits": 0, "purchasePrice": 30.0}),
            ("bat-17", {"id": "bat-17", "medicineId": "med-16", "batchNumber": "AMX-99", "expiryDate": now - dt.timedelta(days=15), "quantityUnits": 100, "purchasePrice": 125.0}),
            ("bat-18", {"id": "bat-18", "medicineId": "med-17", "batchNumber": "GRV-44", "expiryDate": now + dt.timedelta(days=320), "quantityUnits": 220, "purchasePrice": 38.0}),
        ],
        "stock_adjustments": [
            ("adj-1", {"id": "adj-1", "medicineId": "med-1", "medicineName": "Panadol 500mg", "batchNumber": "B-2401", "type": "damage", "quantityUnits": -2, "reason": "2 tablets crushed in blister strip during shelf restocking", "date": now - dt.timedelta(days=1), "adjustedBy": "Tariq Mahmood"}),
            ("adj-2", {"id": "adj-2", "medicineId": "med-16", "medicineName": "Amoxil 500mg", "batchNumber": "AMX-99", "type": "disposal", "quantityUnits": 0, "reason": "Quarantined expired batch AMX-99 pending supplier return", "date": now - dt.timedelta(hours=12), "adjustedBy": "Tariq Mahmood"}),
        ],
        "sales": [
            ("sale-1", {"id": "sale-1", "invoiceNumber": "INV-1001", "date": now - dt.timedelta(hours=3), "customerName": "Muhammad Aslam", "items": [{"medicineId": "med-1", "medicineName": "Panadol 500mg", "genericName": "Paracetamol", "isLoose": False, "quantity": 2, "unitsPerPack": 10, "unitPrice": 40.0, "lineTotal": 80.0, "batchAllocations": {}}, {"medicineId": "med-4", "medicineName": "Augmentin 625mg", "genericName": "Amoxicillin + Clavulanic Acid", "isLoose": False, "quantity": 1, "unitsPerPack": 6, "unitPrice": 280.0, "lineTotal": 280.0, "batchAllocations": {}}], "subtotal": 360.0, "discount": 20.0, "netTotal": 340.0, "paymentMethod": "cash", "splitPayment": None, "cashTendered": 500.0, "changeAmount": 160.0, "staffId": "owner-1", "staffName": "Tariq Mahmood", "estimatedCost": 260.0}),
            ("sale-2", {"id": "sale-2", "invoiceNumber": "INV-1002", "date": now - dt.timedelta(hours=2), "customerName": "Haji Bashir Ahmed", "items": [{"medicineId": "med-12", "medicineName": "Surbex Z", "genericName": "Multivitamins + Zinc", "isLoose": False, "quantity": 1, "unitsPerPack": 30, "unitPrice": 380.0, "lineTotal": 380.0, "batchAllocations": {}}, {"medicineId": "med-6", "medicineName": "Brufen 400mg", "genericName": "Ibuprofen", "isLoose": False, "quantity": 2, "unitsPerPack": 10, "unitPrice": 55.0, "lineTotal": 110.0, "batchAllocations": {}}], "subtotal": 490.0, "discount": 10.0, "netTotal": 480.0, "paymentMethod": "card", "splitPayment": None, "cashTendered": 0.0, "changeAmount": 0.0, "staffId": "owner-1", "staffName": "Tariq Mahmood", "estimatedCost": 350.0}),
            ("sale-3", {"id": "sale-3", "invoiceNumber": "INV-1003", "date": now - dt.timedelta(minutes=45), "customerName": "Walk-in Customer", "items": [{"medicineId": "med-3", "medicineName": "Calpol 120mg Syrup", "genericName": "Paracetamol", "isLoose": False, "quantity": 1, "unitsPerPack": 1, "unitPrice": 110.0, "lineTotal": 110.0, "batchAllocations": {}}, {"medicineId": "med-1", "medicineName": "Panadol 500mg", "genericName": "Paracetamol", "isLoose": True, "quantity": 5, "unitsPerPack": 10, "unitPrice": 4.0, "lineTotal": 20.0, "batchAllocations": {}}], "subtotal": 130.0, "discount": 0.0, "netTotal": 130.0, "paymentMethod": "cash", "splitPayment": None, "cashTendered": 200.0, "changeAmount": 70.0, "staffId": "staff-2", "staffName": "Ali Raza", "estimatedCost": 95.0}),
        ],
        "held_bills": [
            ("held-1", {"id": "held-1", "customerName": "Chaudhary Akram", "items": [{"medicineId": "med-7", "medicineName": "Flagyl 400mg", "genericName": "Metronidazole", "isLoose": False, "quantity": 2, "unitsPerPack": 10, "unitPrice": 45.0, "lineTotal": 90.0, "batchAllocations": {}}, {"medicineId": "med-17", "medicineName": "Gravinate 50mg", "genericName": "Dimenhydrinate", "isLoose": False, "quantity": 1, "unitsPerPack": 10, "unitPrice": 50.0, "lineTotal": 50.0, "batchAllocations": {}}], "discount": 10.0, "timestamp": now - dt.timedelta(minutes=25)}),
        ],
        "sale_returns": [
            ("ret-1", {"id": "ret-1", "returnNumber": "RET-3001", "invoiceNumber": "INV-1001", "date": now - dt.timedelta(hours=1), "customerName": "Muhammad Aslam", "items": [{"medicineId": "med-1", "medicineName": "Panadol 500mg", "isLoose": False, "returnQuantity": 1, "unitPrice": 40.0, "refundAmount": 40.0}], "totalRefund": 40.0, "reason": "Customer already had one strip at home", "refundMethod": "Cash"}),
        ],
        "suppliers": [
            ("sup-1", {"id": "sup-1", "companyName": "GSK Pakistan Distribution", "contactPerson": "Khurram Shehzad", "phone": "0300-8451234", "email": "orders.lahore@gsk.com", "address": "Circular Road, Lahore / Depalpur Depot", "balancePayable": 45000.0}),
            ("sup-2", {"id": "sup-2", "companyName": "Abbott Laboratories Pak Ltd", "contactPerson": "Zahid Mehmood", "phone": "0321-9988776", "email": "zahid@abbottdist.com", "address": "G.T. Road, Okara Region", "balancePayable": 28500.0}),
            ("sup-3", {"id": "sup-3", "companyName": "Getz Pharma Distribution Hub", "contactPerson": "Nasir Abbas", "phone": "0333-6543210", "email": "nasir@getzpharma.pk", "address": "Kachehri Bazar, Okara", "balancePayable": 16200.0}),
            ("sup-4", {"id": "sup-4", "companyName": "Martin Dow Healthcare", "contactPerson": "Bilal Farooq", "phone": "0301-4455667", "email": "bilal.f@martindow.com", "address": "Multan Road Agency, Sahiwal", "balancePayable": 12000.0}),
        ],
        "supplier_ledger": [
            ("ledg-1", {"id": "ledg-1", "supplierId": "sup-1", "type": "goodsReceived", "amount": 60000.0, "date": now - dt.timedelta(days=7), "reference": "GRN-1901", "notes": "Stock delivery: Panadol, Augmentin & Polyfax", "balanceAfter": 60000.0}),
            ("ledg-2", {"id": "ledg-2", "supplierId": "sup-1", "type": "paymentMade", "amount": 15000.0, "date": now - dt.timedelta(days=3), "reference": "PAY-5001", "notes": "Partial cash settlement to GSK rep", "balanceAfter": 45000.0}),
        ],
        "purchase_orders": [
            ("po-1", {"id": "po-1", "poNumber": "PO-2001", "supplierId": "sup-1", "supplierName": "GSK Pakistan Distribution", "orderDate": now - dt.timedelta(days=2), "expectedDeliveryDate": now + dt.timedelta(days=2), "status": "sent", "items": [{"medicineId": "med-1", "medicineName": "Panadol 500mg", "packQuantity": 50, "purchasePricePerPack": 32.0}, {"medicineId": "med-4", "medicineName": "Augmentin 625mg", "packQuantity": 20, "purchasePricePerPack": 230.0}], "totalAmount": 6200.0, "notes": "Urgent delivery needed by Saturday."}),
            ("po-2", {"id": "po-2", "poNumber": "PO-2002", "supplierId": "sup-2", "supplierName": "Abbott Laboratories Pak Ltd", "orderDate": now - dt.timedelta(days=5), "expectedDeliveryDate": None, "status": "received", "items": [{"medicineId": "med-6", "medicineName": "Brufen 400mg", "packQuantity": 40, "purchasePricePerPack": 42.0}, {"medicineId": "med-12", "medicineName": "Surbex Z", "packQuantity": 15, "purchasePricePerPack": 300.0}], "totalAmount": 6180.0, "notes": "Standard monthly refill"}),
        ],
        "purchase_returns": [
            ("pr-1", {"id": "pr-1", "returnNumber": "PR-2001", "supplierId": "sup-1", "supplierName": "GSK Pakistan Distribution", "medicineId": "med-16", "medicineName": "Amoxil 500mg", "batchNumber": "AMX-99", "packQuantity": 2, "unitPrice": 125.0, "totalAmount": 250.0, "reason": "Near/Expired stock claim submitted to distributor", "date": now - dt.timedelta(days=1)}),
        ],
        "doctors": [
            ("doc-1", {"id": "doc-1", "name": "Dr. Muhammad Irfan", "clinicHospital": "THQ Hospital / Private Clinic Hujra", "phone": "0300-9876543", "licenseNumber": "PMDC-44211-P"}),
            ("doc-2", {"id": "doc-2", "name": "Dr. Naveed Akhtar", "clinicHospital": "Al-Shifa Family Clinic, Main Bazaar", "phone": "0321-1234567", "licenseNumber": "PMDC-38910-P"}),
            ("doc-3", {"id": "doc-3", "name": "Dr. Saima Kausar", "clinicHospital": "Fatima Maternity Hospital, Depalpur Road", "phone": "0333-8765432", "licenseNumber": "PMDC-55102-P"}),
        ],
        "prescriptions": [
            ("rx-1", {"id": "rx-1", "rxNumber": "RX-5001", "patientName": "Muhammad Aslam", "patientAge": 52, "patientGender": "Male", "doctorId": "doc-1", "doctorName": "Dr. Muhammad Irfan", "date": now - dt.timedelta(hours=4), "instructions": "Take medicines after meal with water. Avoid oily food.", "medicines": [{"medicineId": "med-4", "medicineName": "Augmentin 625mg", "dosage": "1 tablet twice daily", "durationDays": 5, "quantity": 10}, {"medicineId": "med-1", "medicineName": "Panadol 500mg", "dosage": "1 tablet thrice daily", "durationDays": 3, "quantity": 9}], "isDispensed": True}),
            ("rx-2", {"id": "rx-2", "rxNumber": "RX-5002", "patientName": "Haji Bashir Ahmed", "patientAge": 68, "patientGender": "Male", "doctorId": "doc-2", "doctorName": "Dr. Naveed Akhtar", "date": now - dt.timedelta(hours=1), "instructions": "Take 1 tablet at night for anxiety/sleep disturbance.", "medicines": [{"medicineId": "med-10", "medicineName": "Lexotanil 3mg", "dosage": "1 tablet at bedtime", "durationDays": 10, "quantity": 10}], "isDispensed": False}),
        ],
        "controlled_drug_entries": [
            ("ctrl-1", {"id": "ctrl-1", "date": now - dt.timedelta(days=2), "medicineId": "med-10", "medicineName": "Lexotanil 3mg", "patientName": "Haji Bashir Ahmed", "doctorName": "Dr. Naveed Akhtar", "prescriptionNumber": "RX-4998", "quantityDispensed": 10, "remainingStockUnits": 150, "pharmacistName": "Tariq Mahmood (Owner)"}),
            ("ctrl-2", {"id": "ctrl-2", "date": now - dt.timedelta(days=5), "medicineId": "med-11", "medicineName": "Rivotril 2mg", "patientName": "Akram Ali", "doctorName": "Dr. Muhammad Irfan", "prescriptionNumber": "RX-4985", "quantityDispensed": 10, "remainingStockUnits": 120, "pharmacistName": "Tariq Mahmood (Owner)"}),
        ],
        "cash_registers": [
            ("reg-1", {"id": "reg-1", "openingTime": now - dt.timedelta(hours=6), "closingTime": None, "openingCash": 5000.0, "totalCashSales": 470.0, "totalCashExpenses": 1150.0, "expectedCash": 4320.0, "actualCash": 0.0, "difference": 0.0, "isOpen": True, "notes": "", "openedBy": "Tariq Mahmood", "closedBy": None}),
        ],
        "expenses": [
            ("exp-1", {"id": "exp-1", "category": "teaSnacks", "amount": 350.0, "description": "Morning tea and biscuits for shop staff", "paymentMethod": "Cash", "date": now - dt.timedelta(hours=4), "recordedBy": "Tariq Mahmood"}),
            ("exp-2", {"id": "exp-2", "category": "supplies", "amount": 800.0, "description": "Plastic packaging bags and thermal receipt paper roll", "paymentMethod": "Cash", "date": now - dt.timedelta(hours=2), "recordedBy": "Tariq Mahmood"}),
        ],
        "daily_closings": [
            ("dcs-1", {"id": "dcs-1", "date": now - dt.timedelta(days=1), "openingCash": 5000.0, "cashSales": 14250.0, "cardSales": 3850.0, "totalSales": 18100.0, "totalExpenses": 1450.0, "expectedCashInDrawer": 17800.0, "actualCashCounted": 17800.0, "difference": 0.0, "notes": "Yesterday closing balanced cleanly.", "closedBy": "Tariq Mahmood", "isFinalized": True}),
        ],
        "activity_logs": [
            ("act-1", {"id": "act-1", "timestamp": now - dt.timedelta(hours=5), "userName": "Tariq Mahmood", "role": "Owner", "action": "Login", "details": "User logged in successfully"}),
            ("act-2", {"id": "act-2", "timestamp": now - dt.timedelta(hours=3), "userName": "Tariq Mahmood", "role": "Owner", "action": "New Sale", "details": "Created invoice INV-1001 (Rs 340)"}),
            ("act-3", {"id": "act-3", "timestamp": now - dt.timedelta(hours=2), "userName": "Tariq Mahmood", "role": "Owner", "action": "New Sale", "details": "Created card invoice INV-1002 (Rs 480)"}),
            ("act-4", {"id": "act-4", "timestamp": now - dt.timedelta(minutes=45), "userName": "Ali Raza", "role": "Staff", "action": "New Sale", "details": "Created cash invoice INV-1003 (Rs 130)"}),
        ],
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Seed all 20 Cloud Firestore collections for Tariq Medical Store."
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Check connection and document counts without writing.",
    )
    args = parser.parse_args()

    token, auth_err = try_anonymous_auth()
    if token:
        print("[Auth] Signed in anonymously to Firebase Auth.")
    else:
        print(f"[Auth] Anonymous sign-in unavailable ({auth_err}); trying direct Firestore rules...")

    if args.check:
        had_error = False
        for col in ALL_COLLECTIONS:
            cnt, msg = count_collection(col, token)
            if cnt is None:
                had_error = True
                print(f"  {col}: ERROR ({msg})")
            else:
                print(f"  {col}: {cnt} docs")
        return 1 if had_error else 0

    seed_data = build_seed_data()
    all_writes: list[tuple[str, str, dict[str, Any]]] = []
    for col in ALL_COLLECTIONS:
        for doc_id, fields in seed_data.get(col, []):
            all_writes.append((col, doc_id, fields))

    ok, msg = commit_batch(all_writes, token)
    if not ok:
        print(f"  [FAIL] Batch commit failed: {msg}")
        if "403" in msg or "PERMISSION_DENIED" in msg:
            print(
                "\n[Blocked] Cloud Firestore Rules rejected writes (PERMISSION_DENIED).\n"
                "In Firebase Console:\n"
                "  1. Enable Authentication -> Sign-in method -> Anonymous (for auth rule),\n"
                "     OR deploy firestore.rules: firebase deploy --only firestore:rules --project tariq-medical-store\n"
                "  2. Re-run: python tool/seed_firestore.py"
            )
            return 2
        return 1

    for col in ALL_COLLECTIONS:
        docs = seed_data.get(col, [])
        print(f"  [OK] {col}: {len(docs)} documents seeded")

    print(f"\nDone! Seeded {len(all_writes)} documents across {len(ALL_COLLECTIONS)} collections.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
