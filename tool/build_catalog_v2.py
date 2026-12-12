#!/usr/bin/env python3
"""Reproducible builder for Sique Food Catalog v2 (assets/database/foods_master.db).

Preserves SQLite schema v8 and all existing food_id primary keys so historical
food_logs.food_id joins never break:
  1. Soft-hides synthetic variant clone rows (is_verified = -1) while protecting
     all is_single_ingredient = 1 reference rows.
  2. Normalizes all inconsistent region strings to 10 canonical labels.
  3. Maps icon_svg values across all rows to a curated 30-SVG asset set.
  4. Seeds 70 curated everyday Middle-Eastern, Indo-Chinese, South Indian,
     Bakery, Street, and Gym staple foods with realistic portion_units and
     verified diet/allergen tags.
  5. Rebuilds foods_fts and runs VACUUM.
"""

from __future__ import annotations

import os
import re
import sqlite3
from pathlib import Path

DB_PATH = Path(__file__).resolve().parents[1] / "assets" / "database" / "foods_master.db"

# Curated 30-SVG set (every file verified on disk in assets/foods/)
CURATED_SVGS = {
    "i1.svg",
    "i2.svg",
    "i3.svg",
    "i4.svg",
    "i5.svg",
    "i6.svg",
    "i7.svg",
    "i13.svg",
    "i14.svg",
    "i20.svg",
    "i21.svg",
    "i22.svg",
    "i23.svg",
    "i24.svg",
    "i101.svg",
    "i102.svg",
    "i103.svg",
    "i104.svg",
    "i105.svg",
    "i201.svg",
    "i202.svg",
    "i301.svg",
    "i401.svg",
    "i402.svg",
    "i501.svg",
    "i549.svg",
    "i601.svg",
    "i602.svg",
    "i701.svg",
    "i740.svg",
}

CATEGORY_TO_SVG = {
    "QSR & Dining": "i2.svg",
    "Global Bowls": "i2.svg",
    "Street Food": "i3.svg",
    "Street Food & Snacks": "i4.svg",
    "Snacks": "i5.svg",
    "Healthy Snacks": "i5.svg",
    "Sweets & Desserts": "i6.svg",
    "Chutneys & Condiments": "i7.svg",
    "Fats & Oils": "i13.svg",
    "Raw Staples & Legumes": "i14.svg",
    "Breads & Flatbreads": "i20.svg",
    "Breads & Rotis": "i21.svg",
    "Breakfast": "i22.svg",
    "South Indian Breakfast": "i23.svg",
    "Tiffin & Breakfast": "i24.svg",
    "Dairy & Eggs": "i101.svg",
    "dairy": "i101.svg",
    "Dairy & Beverages": "i102.svg",
    "Dairy & Raita": "i103.svg",
    "Dairy & Protein": "i104.svg",
    "Beverages & Cafe": "i105.svg",
    "Meat & Poultry": "i201.svg",
    "Seafood": "i202.svg",
    "Seafood & Fish": "i202.svg",
    "Fish & Seafood": "i202.svg",
    "Sports Nutrition": "i301.svg",
    "Supplements": "i301.svg",
    "Vegetarian Curries": "i401.svg",
    "Dals & Lentils": "i402.svg",
    "Millets & Grains": "i501.svg",
    "grain": "i501.svg",
    "Rice & Grains": "i549.svg",
    "Nuts & Seeds": "i601.svg",
    "Dips & Spreads": "i602.svg",
    "Fruits & Produce": "i701.svg",
    "Vegetables": "i740.svg",
    "Traditional Snacks & Specialties": "i1.svg",
    "Indo-Chinese": "i2.svg",
    "Middle Eastern & Grill": "i201.svg",
    "Bakery & Sandwiches": "i20.svg",
}

REGION_MAP = {
    "Global": "Global",
    "Pan-Indian": "Pan-Indian",
    "India": "Pan-Indian",
    "Central": "Pan-Indian",
    "North Indian": "North Indian",
    "North India": "North Indian",
    "North": "North Indian",
    "South Indian": "South Indian",
    "South India": "South Indian",
    "South": "South Indian",
    "Coastal India": "South Indian",
    "East India": "East Indian",
    "East Indian": "East Indian",
    "East": "East Indian",
    "West India": "West Indian",
    "West Indian": "West Indian",
    "West": "West Indian",
    "Fusion": "Indo-Chinese",
    "Indo-Chinese": "Indo-Chinese",
    "Street Food": "Street Food",
    "Middle Eastern": "Middle Eastern",
    "Continental": "Continental",
}

# Synthetic variant clone suffix patterns (never hides is_single_ingredient = 1 rows)
SYNTHETIC_CLONE_PATTERNS = [
    r"Fresh ·",
    r"Regular Serving",
    r"Extra Protein",
    r"Low Oil / Air-Fried",
    r"Large / Double",
    r" - Standard$",
    r"Light / Diet Prep",
    r"Mini / Small",
    r"Small / Half",
    r"\((North|South|East|West) Style\)$",
    r" - Mini Side Portion$",
    r" - Spicy / Masala Twist$",
    r" - High-Protein Variant$",
    r" - High-Protein Fitness Prep$",
    r"\(High-Protein Stuffed / Enriched\)$",
    r" - Small Half Portion$",
    r" - Extra Ghee / Restaurant$",
    r" - Light Oil / Boiled$",
    r" - Sugar-Free / Low-Oil Version$",
    r" - Festive / Extra Rich$",
]
CLONE_RX = re.compile("|".join(SYNTHETIC_CLONE_PATTERNS))

# Seeded v2 everyday foods:
# Tuple: (id, slug, name, category, region, cal, pro, carb, fat, fib, icon_svg,
#         source, aliases, diet_tags, allergen_tags, is_single_ingredient, portions)
# portions: list of (unit_name, gram_weight, is_default)
CURATED_V2_FOODS = [
    # --- Middle-Eastern, Grill & Wraps ---
    (
        9001, "chicken-shawarma-roll", "Chicken Shawarma Roll",
        "Middle Eastern & Grill", "Middle Eastern",
        215.0, 14.5, 22.0, 7.8, 1.8, "i201.svg", "COOKED_GLOBAL",
        "shawarma chicken wrap kuboos pita roll garlic mayo",
        "|meat|", "|gluten|", 0,
        [("1 Roll", 220.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9002, "chicken-shawarma-plate", "Chicken Shawarma Plate",
        "Middle Eastern & Grill", "Middle Eastern",
        195.0, 17.5, 14.0, 7.6, 1.6, "i201.svg", "COOKED_GLOBAL",
        "shawarma platter grilled chicken garlic sauce salad plate",
        "|meat|", "|gluten|", 0,
        [("1 Plate", 300.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9003, "kubboos-chicken-shawarma", "Kubboos Chicken Shawarma",
        "Middle Eastern & Grill", "Middle Eastern",
        220.0, 14.0, 24.0, 7.5, 1.9, "i201.svg", "COOKED_GLOBAL",
        "khubz kuboos shawarma arabic chicken wrap",
        "|meat|", "|gluten|", 0,
        [("1 Roll", 230.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9004, "chicken-shawarma-bowl", "Chicken Shawarma Bowl (No Bread)",
        "Middle Eastern & Grill", "Middle Eastern",
        165.0, 20.5, 6.5, 6.4, 1.5, "i201.svg", "COOKED_GLOBAL",
        "shawarma salad bowl low carb chicken meat",
        "|meat|", "", 0,
        [("1 Bowl", 250.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9005, "paneer-shawarma-roll", "Paneer Shawarma Roll",
        "Middle Eastern & Grill", "Middle Eastern",
        235.0, 9.5, 24.5, 11.0, 2.0, "i20.svg", "COOKED_INDIAN",
        "veg paneer shawarma wrap roll cottage cheese",
        "|vegetarian|dairy|", "|dairy|gluten|", 0,
        [("1 Roll", 220.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9006, "rumali-roti", "Rumali Roti",
        "Breads & Flatbreads", "North Indian",
        285.0, 8.2, 54.0, 3.8, 2.2, "i20.svg", "COOKED_INDIAN",
        "roomali roti thin flatbread maida wheat wrap",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Roti", 55.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9007, "alfaham-chicken-grilled", "Alfaham Chicken (Grilled)",
        "Middle Eastern & Grill", "Middle Eastern",
        198.0, 24.5, 2.5, 9.8, 0.4, "i201.svg", "COOKED_GLOBAL",
        "al faham charcoal grilled chicken arabic bbq",
        "|meat|", "", 0,
        [("1 Quarter Piece", 220.0, 1), ("Half Chicken", 420.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9008, "grill-chicken-half", "Grill Chicken (Half)",
        "Middle Eastern & Grill", "Middle Eastern",
        192.0, 25.0, 1.8, 9.2, 0.2, "i201.svg", "COOKED_GLOBAL",
        "rotisserie grilled chicken half kozhi grill",
        "|meat|", "", 0,
        [("Half Chicken", 400.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9009, "grill-chicken-quarter", "Grill Chicken (Quarter)",
        "Middle Eastern & Grill", "Middle Eastern",
        192.0, 25.0, 1.8, 9.2, 0.2, "i201.svg", "COOKED_GLOBAL",
        "rotisserie grilled chicken quarter leg breast kozhi",
        "|meat|", "", 0,
        [("Quarter Chicken", 200.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9010, "chicken-mandi", "Chicken Mandi",
        "Middle Eastern & Grill", "Middle Eastern",
        178.0, 11.2, 20.5, 5.6, 0.8, "i549.svg", "COOKED_GLOBAL",
        "arabic mandi rice chicken kuzhimandhi basmati",
        "|meat|", "", 0,
        [("1 Plate", 400.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9011, "mutton-mandi", "Mutton Mandi",
        "Middle Eastern & Grill", "Middle Eastern",
        205.0, 11.8, 19.5, 8.8, 0.7, "i549.svg", "COOKED_GLOBAL",
        "arabic lamb goat mandi rice kuzhimandhi",
        "|meat|", "", 0,
        [("1 Plate", 400.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9012, "chicken-kathi-roll", "Chicken Kathi Roll",
        "Street Food", "Street Food",
        232.0, 13.5, 24.0, 9.0, 1.8, "i3.svg", "COOKED_INDIAN",
        "kolkata kati roll chicken paratha wrap",
        "|meat|", "|gluten|", 0,
        [("1 Roll", 210.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9013, "egg-roll-kathi", "Egg Roll (Kathi)",
        "Street Food", "Street Food",
        240.0, 9.2, 26.5, 10.6, 1.6, "i3.svg", "COOKED_INDIAN",
        "kolkata egg kati roll anda paratha wrap",
        "|egg|", "|gluten|", 0,
        [("1 Roll", 190.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9014, "paneer-kathi-roll", "Paneer Kathi Roll",
        "Street Food", "Street Food",
        248.0, 9.8, 25.0, 11.8, 2.0, "i3.svg", "COOKED_INDIAN",
        "paneer tikka roll kati wrap cottage cheese",
        "|vegetarian|dairy|", "|dairy|gluten|", 0,
        [("1 Roll", 210.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9015, "veg-frankie", "Veg Frankie",
        "Street Food", "Street Food",
        225.0, 5.4, 32.0, 8.4, 2.8, "i3.svg", "COOKED_INDIAN",
        "mumbai frankie aloo veg roll wrap street food",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Roll", 180.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9016, "tandoori-chicken-roll", "Tandoori Chicken Roll",
        "Street Food", "North Indian",
        228.0, 14.8, 23.0, 8.4, 1.7, "i3.svg", "COOKED_INDIAN",
        "chicken tikka kathi roll wrap paratha",
        "|meat|", "|gluten|", 0,
        [("1 Roll", 215.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9017, "falafel", "Falafel",
        "Middle Eastern & Grill", "Middle Eastern",
        333.0, 13.3, 31.8, 17.8, 4.9, "i4.svg", "COOKED_GLOBAL",
        "chickpea falafel patties middle eastern",
        "|vegan|vegetarian|", "", 0,
        [("3 Pieces", 90.0, 1), ("1 Piece", 30.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9018, "hummus", "Hummus",
        "Dips & Spreads", "Middle Eastern",
        166.0, 7.9, 14.3, 9.6, 6.0, "i602.svg", "COOKED_GLOBAL",
        "chickpea tahini dip middle eastern spread",
        "|vegan|vegetarian|", "", 0,
        [("2 Tbsp", 30.0, 1), ("1 Small Bowl", 80.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9019, "fried-chicken-crispy", "Fried Chicken (Crispy)",
        "QSR & Dining", "Global",
        265.0, 19.5, 11.5, 15.6, 0.5, "i201.svg", "COOKED_GLOBAL",
        "kfc broasted crispy fried chicken drumstick",
        "|meat|", "|gluten|", 0,
        [("1 Piece", 120.0, 1), ("2 Pieces", 240.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9020, "chicken-65", "Chicken 65",
        "Meat & Poultry", "South Indian",
        245.0, 18.2, 10.4, 14.5, 0.9, "i201.svg", "COOKED_INDIAN",
        "spicy fried chicken 65 hyderabadi chennai starter",
        "|meat|", "", 0,
        [("1 Plate (6 pcs)", 150.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9021, "hyderabadi-haleem", "Hyderabadi Haleem",
        "Meat & Poultry", "South Indian",
        195.0, 11.5, 16.0, 9.5, 2.2, "i201.svg", "COOKED_INDIAN",
        "mutton chicken wheat lentil haleem ramzan",
        "|meat|", "|gluten|", 0,
        [("1 Bowl", 250.0, 1), ("100g", 100.0, 0)],
    ),

    # --- Indo-Chinese & Fast Casual ---
    (
        9022, "chicken-fried-rice", "Chicken Fried Rice",
        "Indo-Chinese", "Indo-Chinese",
        175.0, 9.8, 22.0, 5.2, 1.3, "i549.svg", "COOKED_INDIAN",
        "indo chinese chicken fried rice wok chawal",
        "|meat|", "|soy|", 0,
        [("1 Plate", 320.0, 1), ("1 Bowl", 220.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9023, "egg-fried-rice", "Egg Fried Rice",
        "Indo-Chinese", "Indo-Chinese",
        168.0, 6.8, 23.5, 5.1, 1.2, "i549.svg", "COOKED_INDIAN",
        "anda fried rice indo chinese egg wok rice",
        "|egg|", "|soy|", 0,
        [("1 Plate", 300.0, 1), ("1 Bowl", 200.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9024, "veg-fried-rice", "Veg Fried Rice",
        "Indo-Chinese", "Indo-Chinese",
        152.0, 3.6, 25.0, 4.1, 1.9, "i549.svg", "COOKED_INDIAN",
        "vegetable fried rice indo chinese wok chawal",
        "|vegan|vegetarian|", "|soy|", 0,
        [("1 Plate", 300.0, 1), ("1 Bowl", 200.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9025, "schezwan-fried-rice-veg", "Schezwan Fried Rice (Veg)",
        "Indo-Chinese", "Indo-Chinese",
        165.0, 3.8, 25.5, 5.2, 2.0, "i549.svg", "COOKED_INDIAN",
        "szechuan spicy veg fried rice indo chinese",
        "|vegan|vegetarian|", "|soy|", 0,
        [("1 Plate", 300.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9026, "schezwan-chicken-fried-rice", "Schezwan Chicken Fried Rice",
        "Indo-Chinese", "Indo-Chinese",
        186.0, 10.0, 22.5, 6.2, 1.4, "i549.svg", "COOKED_INDIAN",
        "szechuan spicy chicken fried rice indo chinese",
        "|meat|", "|soy|", 0,
        [("1 Plate", 320.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9027, "veg-hakka-noodles", "Veg Hakka Noodles",
        "Indo-Chinese", "Indo-Chinese",
        172.0, 4.8, 26.0, 5.4, 2.1, "i2.svg", "COOKED_INDIAN",
        "chowmein veg noodles hakka indo chinese",
        "|vegan|vegetarian|", "|gluten|soy|", 0,
        [("1 Plate", 280.0, 1), ("1 Bowl", 200.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9028, "chicken-hakka-noodles", "Chicken Hakka Noodles",
        "Indo-Chinese", "Indo-Chinese",
        188.0, 10.2, 23.0, 6.1, 1.6, "i2.svg", "COOKED_INDIAN",
        "chicken chowmein hakka noodles indo chinese",
        "|meat|", "|gluten|soy|", 0,
        [("1 Plate", 300.0, 1), ("1 Bowl", 220.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9029, "egg-noodles-indo-chinese", "Egg Noodles (Indo-Chinese)",
        "Indo-Chinese", "Indo-Chinese",
        182.0, 7.6, 24.5, 5.9, 1.7, "i2.svg", "COOKED_INDIAN",
        "egg chowmein hakka anda noodles",
        "|egg|", "|gluten|soy|", 0,
        [("1 Plate", 290.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9030, "schezwan-noodles-veg", "Schezwan Noodles (Veg)",
        "Indo-Chinese", "Indo-Chinese",
        184.0, 4.9, 26.5, 6.5, 2.0, "i2.svg", "COOKED_INDIAN",
        "szechuan spicy noodles chowmein indo chinese",
        "|vegan|vegetarian|", "|gluten|soy|", 0,
        [("1 Plate", 280.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9031, "gobi-manchurian-dry", "Gobi Manchurian (Dry)",
        "Indo-Chinese", "Indo-Chinese",
        210.0, 4.2, 24.5, 10.5, 2.8, "i4.svg", "COOKED_INDIAN",
        "cauliflower manchurian dry crispy indo chinese starter",
        "|vegan|vegetarian|", "|gluten|soy|", 0,
        [("1 Plate", 200.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9032, "gobi-manchurian-gravy", "Gobi Manchurian (Gravy)",
        "Indo-Chinese", "Indo-Chinese",
        162.0, 3.4, 19.5, 7.8, 2.3, "i401.svg", "COOKED_INDIAN",
        "cauliflower manchurian gravy indo chinese curry",
        "|vegan|vegetarian|", "|gluten|soy|", 0,
        [("1 Bowl", 220.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9033, "veg-manchurian", "Veg Manchurian",
        "Indo-Chinese", "Indo-Chinese",
        185.0, 4.0, 21.5, 9.2, 2.6, "i401.svg", "COOKED_INDIAN",
        "vegetable manchurian balls dry gravy indo chinese",
        "|vegan|vegetarian|", "|gluten|soy|", 0,
        [("1 Plate (6 balls)", 200.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9034, "chilli-chicken", "Chilli Chicken",
        "Indo-Chinese", "Indo-Chinese",
        208.0, 16.5, 11.5, 10.6, 1.1, "i201.svg", "COOKED_INDIAN",
        "chili chicken dry gravy indo chinese starter",
        "|meat|", "|gluten|soy|", 0,
        [("1 Plate", 200.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9035, "chilli-paneer", "Chilli Paneer",
        "Indo-Chinese", "Indo-Chinese",
        228.0, 10.8, 13.0, 14.8, 1.4, "i401.svg", "COOKED_INDIAN",
        "chili paneer dry gravy indo chinese cottage cheese",
        "|vegetarian|dairy|", "|dairy|gluten|soy|", 0,
        [("1 Plate", 200.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9036, "steamed-veg-momos", "Steamed Veg Momos",
        "Street Food", "Indo-Chinese",
        148.0, 4.5, 25.0, 3.2, 2.2, "i3.svg", "COOKED_INDIAN",
        "veg dimsum dumplings momo steamed street food",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Plate (6 pcs)", 180.0, 1), ("1 Piece", 30.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9037, "steamed-chicken-momos", "Steamed Chicken Momos",
        "Street Food", "Indo-Chinese",
        168.0, 11.5, 20.5, 4.2, 1.1, "i3.svg", "COOKED_INDIAN",
        "chicken dimsum dumplings momo steamed street food",
        "|meat|", "|gluten|", 0,
        [("1 Plate (6 pcs)", 180.0, 1), ("1 Piece", 30.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9038, "fried-momos-veg", "Fried Momos (Veg)",
        "Street Food", "Indo-Chinese",
        235.0, 4.8, 29.0, 11.0, 2.0, "i3.svg", "COOKED_INDIAN",
        "crispy fried momo dumplings street food",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Plate (6 pcs)", 190.0, 1), ("1 Piece", 32.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9039, "tandoori-momos-chicken", "Tandoori Momos (Chicken)",
        "Street Food", "Indo-Chinese",
        215.0, 12.2, 21.0, 9.0, 1.2, "i3.svg", "COOKED_INDIAN",
        "grilled tandoori chicken momo dumplings street food",
        "|meat|", "|dairy|gluten|", 0,
        [("1 Plate (6 pcs)", 200.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9040, "veg-spring-roll", "Veg Spring Roll",
        "Indo-Chinese", "Indo-Chinese",
        245.0, 4.6, 28.0, 12.8, 2.4, "i4.svg", "COOKED_INDIAN",
        "crispy vegetable spring rolls indo chinese snack",
        "|vegan|vegetarian|", "|gluten|soy|", 0,
        [("2 Rolls", 130.0, 1), ("1 Roll", 65.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9041, "maggi-masala-noodles-cooked", "Maggi Masala Noodles (Cooked)",
        "Street Food & Snacks", "Pan-Indian",
        138.0, 3.2, 20.5, 4.8, 1.1, "i4.svg", "COOKED_INDIAN",
        "instant masala noodles maggi maggie cooked bowl",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Pack Cooked", 220.0, 1), ("100g", 100.0, 0)],
    ),

    # --- South Indian, Bakery, Street & Everyday Staples ---
    (
        9042, "chicken-kothu-parotta", "Chicken Kothu Parotta",
        "Street Food", "South Indian",
        218.0, 11.8, 22.5, 8.8, 1.6, "i3.svg", "COOKED_INDIAN",
        "kothu parota madurai tamil street food shredded chicken paratha",
        "|meat|", "|gluten|", 0,
        [("1 Plate", 320.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9043, "egg-kothu-parotta", "Egg Kothu Parotta",
        "Street Food", "South Indian",
        212.0, 8.6, 24.0, 9.0, 1.7, "i3.svg", "COOKED_INDIAN",
        "muttai kothu parota tamil street food egg shredded paratha",
        "|egg|", "|gluten|", 0,
        [("1 Plate", 300.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9044, "veg-kothu-parotta", "Veg Kothu Parotta",
        "Street Food", "South Indian",
        198.0, 5.2, 27.5, 7.4, 2.3, "i3.svg", "COOKED_INDIAN",
        "vegetable kothu parota tamil street food shredded paratha",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Plate", 300.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9045, "malabar-parotta", "Malabar Parotta",
        "Breads & Flatbreads", "South Indian",
        312.0, 6.8, 46.5, 11.0, 1.8, "i20.svg", "COOKED_INDIAN",
        "kerala porotta flaky parota layered maida flatbread",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Parotta", 85.0, 1), ("2 Parottas", 170.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9046, "egg-puff-bakery", "Egg Puff (Bakery)",
        "Bakery & Sandwiches", "Street Food",
        315.0, 8.8, 30.0, 17.8, 1.4, "i20.svg", "COOKED_INDIAN",
        "muttai puffs bakery egg pastry patties tea snack",
        "|egg|", "|gluten|", 0,
        [("1 Puff", 95.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9047, "veg-puff-bakery", "Veg Puff (Bakery)",
        "Bakery & Sandwiches", "Street Food",
        305.0, 5.2, 34.0, 16.5, 2.1, "i20.svg", "COOKED_INDIAN",
        "vegetable puffs bakery curry puff patties tea snack",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Puff", 85.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9048, "aloo-bonda", "Aloo Bonda",
        "Street Food", "South Indian",
        260.0, 4.8, 32.0, 12.6, 2.9, "i3.svg", "COOKED_INDIAN",
        "urulaikizhangu potato bonda batata vada fried snack",
        "|vegan|vegetarian|", "", 0,
        [("2 Pieces", 110.0, 1), ("1 Piece", 55.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9049, "mirchi-bajji", "Mirchi Bajji",
        "Street Food", "South Indian",
        255.0, 5.4, 28.0, 13.5, 3.1, "i3.svg", "COOKED_INDIAN",
        "milagai chilli bhajji pakora street food",
        "|vegan|vegetarian|", "", 0,
        [("2 Pieces", 90.0, 1), ("1 Piece", 45.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9050, "onion-bajji", "Onion Bajji",
        "Street Food", "South Indian",
        275.0, 5.8, 29.5, 14.8, 3.0, "i3.svg", "COOKED_INDIAN",
        "vengaya pyaz bhajji onion pakora street food",
        "|vegan|vegetarian|", "", 0,
        [("4 Pieces", 100.0, 1), ("1 Piece", 25.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9051, "rajma-chawal", "Rajma Chawal",
        "Rice & Grains", "North Indian",
        136.0, 4.9, 23.0, 2.6, 3.8, "i549.svg", "COOKED_INDIAN",
        "kidney beans curry and rice punjabi rajma rice bowl",
        "|vegan|vegetarian|", "", 0,
        [("1 Bowl", 320.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9052, "grilled-veg-sandwich", "Grilled Veg Sandwich",
        "Bakery & Sandwiches", "Street Food",
        228.0, 6.2, 31.0, 8.8, 3.1, "i20.svg", "COOKED_INDIAN",
        "bombay grilled vegetable toast sandwich butter",
        "|vegetarian|dairy|", "|dairy|gluten|", 0,
        [("1 Sandwich", 160.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9053, "grilled-chicken-sandwich", "Grilled Chicken Sandwich",
        "Bakery & Sandwiches", "Continental",
        222.0, 14.8, 23.0, 7.6, 2.1, "i20.svg", "COOKED_GLOBAL",
        "chicken mayo grilled toast sandwich cafe",
        "|meat|", "|gluten|", 0,
        [("1 Sandwich", 180.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9054, "club-sandwich", "Club Sandwich (Chicken & Egg)",
        "Bakery & Sandwiches", "Continental",
        242.0, 13.6, 22.5, 10.8, 1.9, "i20.svg", "COOKED_GLOBAL",
        "triple decker chicken egg club sandwich cafe",
        "|meat|", "|gluten|", 0,
        [("1 Sandwich", 240.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9055, "red-sauce-pasta-arrabbiata", "Red Sauce Pasta (Arrabbiata)",
        "QSR & Dining", "Continental",
        148.0, 4.8, 23.5, 3.8, 2.2, "i2.svg", "COOKED_GLOBAL",
        "penne tomato arabbiata pasta italian veg",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("1 Bowl", 280.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9056, "white-sauce-pasta-alfredo", "White Sauce Pasta (Alfredo)",
        "QSR & Dining", "Continental",
        198.0, 6.4, 22.0, 9.4, 1.5, "i2.svg", "COOKED_GLOBAL",
        "creamy cheese penne alfredo white sauce pasta",
        "|vegetarian|dairy|", "|dairy|gluten|", 0,
        [("1 Bowl", 280.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9057, "chicken-pasta-creamy", "Chicken Pasta (Creamy)",
        "QSR & Dining", "Continental",
        192.0, 12.2, 19.5, 7.2, 1.4, "i2.svg", "COOKED_GLOBAL",
        "creamy grilled chicken penne alfredo pasta",
        "|meat|", "|dairy|gluten|", 0,
        [("1 Bowl", 300.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9058, "brown-bread-whole-wheat", "Brown Bread (Whole Wheat)",
        "Bakery & Sandwiches", "Global",
        252.0, 9.2, 46.5, 3.2, 5.8, "i20.svg", "COOKED_GLOBAL",
        "whole wheat atta brown bread slice toast",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("2 Slices", 60.0, 1), ("1 Slice", 30.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9059, "vanilla-ice-cream", "Vanilla Ice Cream",
        "Sweets & Desserts", "Global",
        207.0, 3.5, 24.0, 11.0, 0.7, "i6.svg", "COOKED_GLOBAL",
        "vanilla scoop icecream dessert dairy",
        "|vegetarian|dairy|", "|dairy|", 0,
        [("1 Scoop", 65.0, 1), ("1 Cup", 130.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9060, "chocolate-ice-cream", "Chocolate Ice Cream",
        "Sweets & Desserts", "Global",
        216.0, 3.8, 28.0, 11.0, 1.2, "i6.svg", "COOKED_GLOBAL",
        "choco scoop icecream dessert dairy",
        "|vegetarian|dairy|", "|dairy|", 0,
        [("1 Scoop", 65.0, 1), ("1 Cup", 130.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9061, "chocolate-milkshake", "Chocolate Milkshake",
        "Beverages & Cafe", "Global",
        118.0, 3.4, 18.5, 3.5, 0.5, "i105.svg", "COOKED_GLOBAL",
        "choco thick shake milkshake cafe drink",
        "|vegetarian|dairy|", "|dairy|", 0,
        [("1 Glass (300ml)", 300.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9062, "cold-coffee-cafe-style", "Cold Coffee (Cafe Style)",
        "Beverages & Cafe", "Pan-Indian",
        88.0, 2.8, 12.5, 3.0, 0.0, "i105.svg", "COOKED_INDIAN",
        "iced coffee frappe cold coffee milk cafe",
        "|vegetarian|dairy|", "|dairy|", 0,
        [("1 Glass (300ml)", 300.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9063, "cola-soft-drink", "Cola / Soft Drink (Coke / Pepsi)",
        "Beverages & Cafe", "Global",
        42.0, 0.0, 10.6, 0.0, 0.0, "i105.svg", "COOKED_GLOBAL",
        "coca cola pepsi thums up soda aerated soft drink",
        "|vegan|vegetarian|", "", 0,
        [("1 Can (330ml)", 330.0, 1), ("1 Glass (250ml)", 250.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9064, "diet-cola-zero-sugar", "Diet Cola (Zero Sugar)",
        "Beverages & Cafe", "Global",
        0.5, 0.0, 0.0, 0.0, 0.0, "i105.svg", "COOKED_GLOBAL",
        "diet coke pepsi black coke zero sugar free cola soda",
        "|vegan|vegetarian|", "", 0,
        [("1 Can (330ml)", 330.0, 1), ("1 Glass (250ml)", 250.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9065, "digestive-biscuit", "Digestive Biscuit",
        "Snacks", "Pan-Indian",
        478.0, 7.2, 65.0, 20.5, 5.5, "i5.svg", "COOKED_GLOBAL",
        "mcvities nutrichoice wheat digestive biscuits tea snack",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("2 Biscuits", 30.0, 1), ("1 Biscuit", 15.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9066, "marie-biscuit", "Marie Biscuit",
        "Snacks", "Pan-Indian",
        438.0, 7.6, 76.5, 11.0, 2.2, "i5.svg", "COOKED_INDIAN",
        "britannia marie gold light tea biscuit",
        "|vegan|vegetarian|", "|gluten|", 0,
        [("4 Biscuits", 24.0, 1), ("2 Biscuits", 12.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9067, "dark-chocolate-70", "Dark Chocolate (70%+)",
        "Sweets & Desserts", "Global",
        598.0, 7.8, 45.9, 42.6, 10.9, "i6.svg", "COOKED_GLOBAL",
        "amul lindt 70 percent dark chocolate cocoa bar",
        "|vegan|vegetarian|", "", 0,
        [("2 Squares", 20.0, 1), ("1 Square", 10.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9068, "whey-protein-bar", "Whey Protein Bar",
        "Sports Nutrition", "Global",
        365.0, 33.3, 35.0, 11.0, 8.0, "i301.svg", "COOKED_GLOBAL",
        "yoga bar max protein muscleblaze gym whey bar",
        "|vegetarian|dairy|", "|dairy|", 0,
        [("1 Bar", 60.0, 1), ("100g", 100.0, 0)],
    ),
    (
        9069, "peanut-butter-unsweetened-natural", "Peanut Butter (Unsweetened Natural)",
        "Nuts & Seeds", "Global",
        598.0, 25.0, 20.0, 50.0, 8.0, "i601.svg", "COOKED_GLOBAL",
        "natural groundnut peanut butter unsweetened gym spread",
        "|vegan|vegetarian|", "|nuts|", 1,
        [("1 Tbsp", 16.0, 1), ("2 Tbsp", 32.0, 0), ("100g", 100.0, 0)],
    ),
    (
        9070, "peanut-butter-creamy", "Peanut Butter (Creamy)",
        "Dips & Spreads", "Global",
        588.0, 22.5, 24.0, 48.0, 6.0, "i602.svg", "COOKED_GLOBAL",
        "smooth creamy peanut butter spread groundnut",
        "|vegan|vegetarian|", "|nuts|", 0,
        [("1 Tbsp", 16.0, 1), ("2 Tbsp", 32.0, 0), ("100g", 100.0, 0)],
    ),
]


def build_catalog() -> None:
    if not DB_PATH.exists():
        raise FileNotFoundError(f"Catalog database not found at {DB_PATH}")

    conn = sqlite3.connect(str(DB_PATH))
    cur = conn.cursor()

    try:
        cur.execute("BEGIN TRANSACTION;")

        # 1. Soft-hide synthetic variant clones (never delete rows, never hide single-ingredient foods)
        all_rows = cur.execute(
            "SELECT id, name, is_verified, is_single_ingredient, category, region, icon_svg FROM foods WHERE id < 9001"
        ).fetchall()

        hidden_count = 0
        region_updated = 0
        svg_updated = 0

        for row_id, name, is_verified, is_single, category, region, icon_svg in all_rows:
            new_verified = is_verified
            if is_single == 0 and CLONE_RX.search(name):
                new_verified = -1
                hidden_count += 1

            # Normalize region
            new_region = REGION_MAP.get(region, "Pan-Indian")
            if category in ("Street Food", "Street Food & Snacks") and new_region == "Pan-Indian":
                new_region = "Street Food"
            if new_region != region:
                region_updated += 1

            # Map icon_svg to curated 30-SVG set
            new_svg = icon_svg if icon_svg in CURATED_SVGS else CATEGORY_TO_SVG.get(category, "i1.svg")
            # Prefer category-specific SVG over generic i2.svg/i14.svg/legacy tokens for richer icon variety
            if icon_svg not in CURATED_SVGS or icon_svg in ("i2.svg", "i14.svg"):
                new_svg = CATEGORY_TO_SVG.get(category, new_svg)
            if new_svg != icon_svg:
                svg_updated += 1

            if new_verified != is_verified or new_region != region or new_svg != icon_svg:
                cur.execute(
                    "UPDATE foods SET is_verified = ?, region = ?, icon_svg = ? WHERE id = ?",
                    (new_verified, new_region, new_svg, row_id),
                )

        # 2. Seed curated v2 everyday foods (idempotent upsert by id)
        next_portion_id = 30001
        for item in CURATED_V2_FOODS:
            (
                fid, slug, name, category, region, cal, pro, carb, fat, fib,
                icon_svg, source, aliases, diet_tags, allergen_tags,
                is_single, portions,
            ) = item
            assert icon_svg in CURATED_SVGS, f"Unmapped SVG {icon_svg} for {name}"
            uuid = f"sique-v2-{slug}"
            cur.execute(
                """
                INSERT INTO foods (
                  id, uuid, name, category, region, calories, protein, carbs,
                  fat, fiber, icon_svg, source, aliases, is_verified,
                  diet_tags, allergen_tags, tags_verified, is_single_ingredient
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, 1, ?)
                ON CONFLICT(id) DO UPDATE SET
                  uuid = excluded.uuid,
                  name = excluded.name,
                  category = excluded.category,
                  region = excluded.region,
                  calories = excluded.calories,
                  protein = excluded.protein,
                  carbs = excluded.carbs,
                  fat = excluded.fat,
                  fiber = excluded.fiber,
                  icon_svg = excluded.icon_svg,
                  source = excluded.source,
                  aliases = excluded.aliases,
                  is_verified = 1,
                  diet_tags = excluded.diet_tags,
                  allergen_tags = excluded.allergen_tags,
                  tags_verified = 1,
                  is_single_ingredient = excluded.is_single_ingredient
                """,
                (
                    fid, uuid, name, category, region, cal, pro, carb, fat, fib,
                    icon_svg, source, aliases, diet_tags, allergen_tags, is_single,
                ),
            )
            cur.execute("DELETE FROM portion_units WHERE food_id = ?", (fid,))
            for unit_name, gram_weight, is_default in portions:
                cur.execute(
                    """
                    INSERT INTO portion_units (id, food_id, unit_name, gram_weight, is_default)
                    VALUES (?, ?, ?, ?, ?)
                    """,
                    (next_portion_id, fid, unit_name, gram_weight, is_default),
                )
                next_portion_id += 1

        # 3. Rebuild FTS5 index
        cur.execute("INSERT INTO foods_fts(foods_fts) VALUES('rebuild');")
        cur.execute("COMMIT;")

        # 4. Compact database file
        cur.execute("VACUUM;")

        total_foods = cur.execute("SELECT COUNT(*) FROM foods").fetchone()[0]
        visible_foods = cur.execute("SELECT COUNT(*) FROM foods WHERE is_verified >= 0").fetchone()[0]
        distinct_regions = cur.execute("SELECT DISTINCT region FROM foods ORDER BY region").fetchall()
        distinct_svgs = cur.execute("SELECT DISTINCT icon_svg FROM foods ORDER BY icon_svg").fetchall()

        print(f"Catalog v2 built successfully at {DB_PATH}")
        print(f"  Total foods: {total_foods}")
        print(f"  Visible foods (is_verified >= 0): {visible_foods}")
        print(f"  Soft-hidden synthetic clones (is_verified = -1): {hidden_count}")
        print(f"  Seeded curated v2 foods: {len(CURATED_V2_FOODS)}")
        print(f"  Regions normalized: {region_updated} rows -> {[r[0] for r in distinct_regions]}")
        print(f"  SVGs updated: {svg_updated} rows -> {len(distinct_svgs)} distinct SVGs")
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


if __name__ == "__main__":
    build_catalog()
