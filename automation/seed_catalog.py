"""
Seed 7 categories, 52 realistic AquaPurex water-purifier products, and 3 coupons into Cloud Firestore.
Usage:
    python seed_catalog.py
Requires FIREBASE_CREDENTIALS_PATH or FIREBASE_CREDENTIALS_JSON in environment / .env
"""
import os
import sys
from datetime import datetime, timezone
from dotenv import load_dotenv

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend")))
load_dotenv(os.path.join(os.path.dirname(__file__), "..", "backend", ".env"))

from app.firebase_client import get_db  # noqa: E402

CATEGORIES = [
    {"id": "purifiers", "name": "Water Purifiers", "slug": "water-purifiers", "sortOrder": 1, "isActive": True,
     "imageUrl": "https://images.unsplash.com/photo-1585687433141-6941f92a76f5?auto=format&fit=crop&w=800&q=80"},
    {"id": "dispensers", "name": "Water Dispensers", "slug": "water-dispensers", "sortOrder": 2, "isActive": True,
     "imageUrl": "https://images.unsplash.com/photo-1548839140-29a749e1cf4d?auto=format&fit=crop&w=800&q=80"},
    {"id": "pumps", "name": "Water Pumps", "slug": "water-pumps", "sortOrder": 3, "isActive": True,
     "imageUrl": "https://images.unsplash.com/photo-1581092160607-ee22621dd758?auto=format&fit=crop&w=800&q=80"},
    {"id": "filters", "name": "Filters", "slug": "filters", "sortOrder": 4, "isActive": True,
     "imageUrl": "https://images.unsplash.com/photo-1563453392212-326f5e854473?auto=format&fit=crop&w=800&q=80"},
    {"id": "cartridges", "name": "Replacement Cartridges", "slug": "replacement-cartridges", "sortOrder": 5, "isActive": True,
     "imageUrl": "https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=800&q=80"},
    {"id": "spares", "name": "Spare Parts", "slug": "spare-parts", "sortOrder": 6, "isActive": True,
     "imageUrl": "https://images.unsplash.com/photo-1581092918056-0c4c3acd3789?auto=format&fit=crop&w=800&q=80"},
    {"id": "accessories", "name": "Accessories", "slug": "accessories", "sortOrder": 7, "isActive": True,
     "imageUrl": "https://images.unsplash.com/photo-1558618666-fcd25c85cd64?auto=format&fit=crop&w=800&q=80"},
]

CATALOG_SPECS = [
    # 10 Water Purifiers
    ("purifiers", "Water Purifiers", "AQP-PUR-001", "AquaPurex Apex RO+UV+UF 12L", 16499, 11800, 3, 22, "7-stage RO+UV+UF+TDS controller with copper-zinc mineralizer."),
    ("purifiers", "Water Purifiers", "AQP-PUR-002", "AquaPurex Zen Under-Sink RO 10L", 18999, 13400, 3, 15, "Compact under-counter RO purifier with pressurized hydro-tank."),
    ("purifiers", "Water Purifiers", "AQP-PUR-003", "AquaPurex Copper+ Alkaline RO", 15499, 11200, 3, 30, "Active copper & alkaline pH 8.5 enrichment purifier for hard water."),
    ("purifiers", "Water Purifiers", "AQP-PUR-004", "AquaPurex Aura UV+UF Gravity+", 8499, 6100, 4, 28, "Zero-wastage UV+UF purifier ideal for municipal water up to 300 TDS."),
    ("purifiers", "Water Purifiers", "AQP-PUR-005", "AquaPurex Titan 25 LPH Commercial RO", 28999, 21500, 2, 10, "Heavy-duty 25 LPH SS-frame RO system for offices and cafes."),
    ("purifiers", "Water Purifiers", "AQP-PUR-006", "AquaPurex Titan 50 LPH Industrial RO", 44999, 34000, 1, 6, "50 LPH dual-membrane RO plant with auto-flush and TDS meter."),
    ("purifiers", "Water Purifiers", "AQP-PUR-007", "AquaPurex Crystal Glass-Front RO", 19999, 14500, 2, 14, "Tempered glass digital display RO with filter-life indicator."),
    ("purifiers", "Water Purifiers", "AQP-PUR-008", "AquaPurex EcoLite 8L RO+TDS", 11499, 8300, 4, 35, "Affordable 8-liter wall-mount RO for borewell water up to 2000 TDS."),
    ("purifiers", "Water Purifiers", "AQP-PUR-009", "AquaPurex Stainless-Tank RO+UV", 22999, 16800, 2, 12, "304 food-grade stainless steel storage tank RO+UV purifier."),
    ("purifiers", "Water Purifiers", "AQP-PUR-010", "AquaPurex Smart IoT RO Purifier", 24999, 18200, 2, 9, "Wi-Fi enabled RO with real-time TDS telemetry and filter alerts."),

    # 7 Water Dispensers
    ("dispensers", "Water Dispensers", "AQP-DSP-001", "AquaPurex Glacier Hot & Cold Dispenser", 12999, 9400, 2, 18, "Floor-standing 3-tap (Hot/Cold/Ambient) dispenser with child lock."),
    ("dispensers", "Water Dispensers", "AQP-DSP-002", "AquaPurex Frost Bottom-Load Dispenser", 15999, 11600, 2, 12, "Hidden bottom-loading cabinet dispenser with stainless cooling tank."),
    ("dispensers", "Water Dispensers", "AQP-DSP-003", "AquaPurex Countertop Mini Hot/Cold", 8999, 6500, 3, 20, "Compact tabletop dispenser for home kitchens and studio offices."),
    ("dispensers", "Water Dispensers", "AQP-DSP-004", "AquaPurex Bottleless Direct-RO Dispenser", 21999, 16200, 2, 8, "Point-of-use plumbed dispenser with built-in 4-stage RO+UV."),
    ("dispensers", "Water Dispensers", "AQP-DSP-005", "AquaPurex Cooling-Cabinet 20L Dispenser", 13999, 10200, 2, 14, "Floor dispenser with 20L refrigerated lower storage compartment."),
    ("dispensers", "Water Dispensers", "AQP-DSP-006", "AquaPurex Stainless Steel 40L Cooler", 27999, 20900, 1, 5, "Commercial 40L/hr stainless water cooler for schools and factories."),
    ("dispensers", "Water Dispensers", "AQP-DSP-007", "AquaPurex Touchless Sensor Dispenser", 17499, 12800, 2, 11, "IR proximity sensor touchless water dispenser for clinics."),

    # 7 Water Pumps
    ("pumps", "Water Pumps", "AQP-PMP-001", "AquaPurex 100 GPD RO Booster Pump", 1899, 1250, 5, 45, "24V DC heavy-duty copper-winding booster pump up to 125 PSI."),
    ("pumps", "Water Pumps", "AQP-PMP-002", "AquaPurex 75 GPD Silent Booster Pump", 1599, 1050, 5, 50, "Low-noise domestic RO diaphragm pump with anti-vibration mounts."),
    ("pumps", "Water Pumps", "AQP-PMP-003", "AquaPurex 300 GPD Commercial Pump", 4499, 3200, 3, 20, "36V DC commercial booster pump for 25–50 LPH RO plants."),
    ("pumps", "Water Pumps", "AQP-PMP-004", "AquaPurex 500 GPD High-Flow Pump", 6999, 5100, 2, 12, "48V DC high-pressure diaphragm pump for industrial membranes."),
    ("pumps", "Water Pumps", "AQP-PMP-005", "AquaPurex Self-Priming 0.5HP Pressure Pump", 5499, 3950, 2, 14, "Brass-impeller domestic pressure booster pump for overhead tanks."),
    ("pumps", "Water Pumps", "AQP-PMP-006", "AquaPurex Submersible Fountain/Utility Pump", 1299, 850, 5, 35, "Compact 40W submersible pump for coolers and hydroponics."),
    ("pumps", "Water Pumps", "AQP-PMP-007", "AquaPurex Pump Head Repair Kit 100 GPD", 599, 380, 10, 60, "OEM diaphragm + bearing + valve plate rebuild kit."),

    # 8 Filters
    ("filters", "Filters", "AQP-FLT-001", "AquaPurex 5-Micron Spun Sediment Filter", 249, 130, 20, 150, "10-inch melt-blown polypropylene sediment pre-filter."),
    ("filters", "Filters", "AQP-FLT-002", "AquaPurex Wound PP Sediment 10-Inch", 349, 190, 20, 120, "High dirt-holding string-wound sediment filter for muddy water."),
    ("filters", "Filters", "AQP-FLT-003", "AquaPurex Pre-Carbon Block (CTO) 10-Inch", 449, 250, 15, 110, "Coconut-shell activated carbon block for chlorine & odor removal."),
    ("filters", "Filters", "AQP-FLT-004", "AquaPurex Granular Activated Carbon (GAC)", 429, 240, 15, 95, "Inline GAC filter for VOC and chemical taste reduction."),
    ("filters", "Filters", "AQP-FLT-005", "AquaPurex Inline Post-Carbon Silver", 499, 280, 15, 90, "Silver-impregnated bacteriostatic post-carbon polishing filter."),
    ("filters", "Filters", "AQP-FLT-006", "AquaPurex UF Hollow Fiber Membrane", 699, 410, 10, 70, "0.01-micron ultrafiltration membrane for bacteria & cyst removal."),
    ("filters", "Filters", "AQP-FLT-007", "AquaPurex 11W UV Quartz Sleeve + Lamp", 899, 540, 10, 55, "Philips-grade 11W UV-C sterilization lamp and quartz glass sleeve."),
    ("filters", "Filters", "AQP-FLT-008", "AquaPurex Jumbo 20-Inch Pre-Filter Housing", 1499, 980, 5, 32, "Whole-house / commercial 20-inch heavy-duty filter housing."),

    # 8 Replacement Cartridges
    ("cartridges", "Replacement Cartridges", "AQP-CRT-001", "AquaPurex 80 GPD TFC RO Membrane", 1299, 780, 10, 80, "High-rejection 96% TDS reduction thin-film composite RO membrane."),
    ("cartridges", "Replacement Cartridges", "AQP-CRT-002", "AquaPurex 100 GPD High-TDS RO Membrane", 1599, 960, 10, 65, "Heavy-duty 13-layer RO membrane rated up to 2500 ppm TDS."),
    ("cartridges", "Replacement Cartridges", "AQP-CRT-003", "AquaPurex 4040 Commercial RO Membrane", 7999, 5800, 2, 10, "4x40 inch FRP commercial RO membrane for 250+ LPH plants."),
    ("cartridges", "Replacement Cartridges", "AQP-CRT-004", "AquaPurex Annual RO Service Kit (4-in-1)", 1999, 1250, 5, 60, "Complete annual kit: Sediment + Pre-Carbon + Post-Carbon + 80GPD Membrane."),
    ("cartridges", "Replacement Cartridges", "AQP-CRT-005", "AquaPurex Alkaline Mineralizer Cartridge", 799, 460, 10, 75, "Adds Ca, Mg, K & raises water pH to 8.0–8.5."),
    ("cartridges", "Replacement Cartridges", "AQP-CRT-006", "AquaPurex Active Copper + Zinc Cartridge", 899, 520, 10, 68, "Infuses natural copper ions and essential zinc minerals."),
    ("cartridges", "Replacement Cartridges", "AQP-CRT-007", "AquaPurex Anti-Scalant Dosing Balls (500g)", 649, 390, 10, 50, "Siliphos anti-scalant spheres to protect RO membranes from scaling."),
    ("cartridges", "Replacement Cartridges", "AQP-CRT-008", "AquaPurex Bayonet Twist-Lock Filter Set", 2499, 1650, 5, 30, "Quick-twist 3-cartridge replacement pack for modular purifiers."),

    # 6 Spare Parts
    ("spares", "Spare Parts", "AQP-SPR-001", "AquaPurex 24V DC Solenoid Valve (SV)", 399, 220, 15, 100, "Brass/nylon electromagnetic inlet shutoff valve with 1/4 push fit."),
    ("spares", "Spare Parts", "AQP-SPR-002", "AquaPurex 24V 2.5A SMPS Power Adapter", 549, 320, 10, 85, "Surge-protected waterproof SMPS power supply for RO purifiers."),
    ("spares", "Spare Parts", "AQP-SPR-003", "AquaPurex Flow Restrictor FR-450", 149, 75, 25, 140, "450 ml/min capillary flow restrictor for 75–100 GPD membranes."),
    ("spares", "Spare Parts", "AQP-SPR-004", "AquaPurex High & Low Pressure Switch Pair", 449, 250, 10, 70, "Auto cut-off LPS & HPS safety switches for tank-full & dry-run."),
    ("spares", "Spare Parts", "AQP-SPR-005", "AquaPurex Auto-Flush Timer Valve (18s)", 699, 430, 10, 40, "Automatic 18-second membrane flush controller to extend life."),
    ("spares", "Spare Parts", "AQP-SPR-006", "AquaPurex Float Switch & Tank Tap Kit", 299, 170, 15, 90, "Food-grade magnetic float switch with leak-proof dispensing tap."),

    # 6 Accessories
    ("accessories", "Accessories", "AQP-ACC-001", "AquaPurex Digital TDS & Temp Meter", 599, 340, 10, 75, "Pocket-sized +/-2% accuracy digital TDS & temperature tester."),
    ("accessories", "Accessories", "AQP-ACC-002", "AquaPurex Glycerin Pressure Gauge 150 PSI", 499, 290, 10, 45, "Shock-proof liquid-filled inline water pressure gauge."),
    ("accessories", "Accessories", "AQP-ACC-003", "AquaPurex Food-Grade RO Pipe (10 Meters)", 349, 195, 15, 110, "NSF-certified 1/4-inch LLDPE flexible water tubing (10m roll)."),
    ("accessories", "Accessories", "AQP-ACC-004", "AquaPurex Quick-Connect Fittings Kit (20pc)", 449, 260, 10, 80, "Assorted 1/4-inch elbows, tees, straight unions, and ball valves."),
    ("accessories", "Accessories", "AQP-ACC-005", "AquaPurex Chrome Gooseneck RO Faucet", 899, 550, 5, 38, "304 stainless steel 360-degree swivel sink faucet for under-sink RO."),
    ("accessories", "Accessories", "AQP-ACC-006", "AquaPurex Pre-Filter Wrench & Wall Bracket", 249, 130, 15, 95, "Heavy-duty spanner wrench and powder-coated mounting clamp."),
]


def seed() -> None:
    db = get_db()
    now = datetime.now(timezone.utc)

    for cat in CATEGORIES:
        db.collection("categories").document(cat["id"]).set(cat)
    print(f"Seeded {len(CATEGORIES)} categories.")

    cat_images = {c["id"]: c["imageUrl"] for c in CATEGORIES}

    for idx, (cat_id, cat_name, sku, name, retail, wholesale, moq, stock, desc) in enumerate(CATALOG_SPECS, start=1):
        doc_id = sku.lower()
        db.collection("products").document(doc_id).set(
            {
                "id": doc_id,
                "sku": sku,
                "name": name,
                "categoryId": cat_id,
                "categoryName": cat_name,
                "description": desc,
                "specifications": {
                    "Brand": "AquaPurex",
                    "Warranty": "1 Year" if cat_id in ("purifiers", "dispensers", "pumps") else "6 Months",
                    "Material": "Food-Grade ABS / SS-304",
                    "Origin": "India",
                },
                "images": [cat_images[cat_id]],
                "retailPrice": float(retail),
                "wholesalePrice": float(wholesale),
                "minOrderQty": int(moq),
                "tierDiscounts": [
                    {"minQty": moq * 2, "discountPercent": 5},
                    {"minQty": moq * 5, "discountPercent": 10},
                ],
                "stock": int(stock),
                "lowStockThreshold": 5,
                "ratingAvg": round(4.3 + (idx % 7) * 0.1, 1),
                "ratingCount": 12 + idx * 3,
                "isActive": True,
                "lastPostedAt": None,
                "createdAt": now,
            }
        )
    print(f"Seeded {len(CATALOG_SPECS)} products.")

    coupons = [
        {"code": "PURE10", "discountType": "percent", "value": 10, "minOrderAmount": 1000, "maxDiscount": 1500, "isActive": True},
        {"code": "SAVE500", "discountType": "flat", "value": 500, "minOrderAmount": 5000, "maxDiscount": 500, "isActive": True},
        {"code": "DEALER5", "discountType": "percent", "value": 5, "minOrderAmount": 10000, "maxDiscount": 5000, "isActive": True},
    ]
    for c in coupons:
        db.collection("coupons").document(c["code"]).set(c)
    print(f"Seeded {len(coupons)} coupons.")


if __name__ == "__main__":
    seed()
