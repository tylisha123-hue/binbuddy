"""Disposal guidance per material (used by the waste scanner).

General Indian guidance; local collection systems vary. Keep it practical and short.
`keywords` are only used in sample (mock) mode to match a user's hint to a material.
"""

GUIDANCE: dict[str, dict] = {
    "PET_BOTTLE": {
        "label": "Plastic bottle (PET)",
        "disposal": ["Empty it and rinse if needed.", "Crush it to save space.",
                     "Put it in dry waste or sell it to a scrap dealer."],
        "recycling": "Widely recycled when clean.",
        "keywords": ["bottle", "pet", "water bottle", "plastic bottle", "बोतल", "प्लास्टिक"],
    },
    "RIGID_PLASTIC": {
        "label": "Hard plastic container",
        "disposal": ["Scrape out food and rinse.", "Let it dry.", "Put it in dry waste."],
        "recycling": "Often recyclable when clean (for example HDPE tubs and cans).",
        "keywords": ["container", "tub", "bucket", "jar plastic", "plastic box", "डिब्बा"],
    },
    "PLASTIC_FILM": {
        "label": "Plastic bag or film",
        "disposal": ["Shake out crumbs and keep it dry.", "Collect bags together in one bag.",
                     "Put them in dry waste; reuse bags where you can."],
        "recycling": "Recyclable only where film is collected separately; thin bags are hard to recycle.",
        "keywords": ["bag", "polythene", "film", "wrapper film", "थैली", "पॉलीथीन"],
    },
    "MULTILAYER_PACKAGING": {
        "label": "Multi-layer packet (chips, snacks)",
        "disposal": ["Empty it completely.", "Put it in dry waste (not wet waste)."],
        "recycling": "Usually not recyclable; often used as fuel or sent to landfill. Reduce use where possible.",
        "keywords": ["chips", "snack", "packet", "wrapper", "kurkure", "biscuit packet", "पैकेट", "चिप्स"],
    },
    "TETRA_PAK": {
        "label": "Carton (Tetra Pak)",
        "disposal": ["Empty and rinse it.", "Flatten it.", "Put it in dry waste."],
        "recycling": "Recyclable only where special facilities exist.",
        "keywords": ["tetra", "carton", "juice box", "milk carton"],
    },
    "CARDBOARD": {
        "label": "Cardboard box",
        "disposal": ["Remove plastic tape if easy.", "Flatten the box and keep it dry.",
                     "Put it in dry waste or sell it to a scrap dealer."],
        "recycling": "Widely recycled when clean and dry.",
        "keywords": ["cardboard", "box", "carton box", "corrugated", "गत्ता", "डब्बा"],
    },
    "NEWSPAPER": {
        "label": "Newspaper",
        "disposal": ["Keep it dry and stack it.", "Sell it to a scrap dealer or put it in dry waste."],
        "recycling": "Widely recycled.",
        "keywords": ["newspaper", "news paper", "अख़बार", "अखबार"],
    },
    "MIXED_PAPER": {
        "label": "Paper",
        "disposal": ["Keep it clean and dry.", "Put it in dry waste or sell it with other paper."],
        "recycling": "Recyclable when clean; paper soiled with food or oil is not.",
        "keywords": ["paper", "notebook", "book", "magazine", "कागज़", "कागज", "कॉपी"],
    },
    "ALUMINIUM_CAN": {
        "label": "Aluminium can",
        "disposal": ["Empty and rinse it.", "Crush it.", "Put it in dry waste or sell it to a scrap dealer."],
        "recycling": "Highly recyclable and valuable.",
        "keywords": ["can", "aluminium", "aluminum", "soda can", "tin", "कैन"],
    },
    "IRON_STEEL": {
        "label": "Iron / steel scrap",
        "disposal": ["Keep sharp edges wrapped.", "Sell it to a scrap dealer or put it in dry waste."],
        "recycling": "Recyclable.",
        "keywords": ["iron", "steel", "metal", "scrap", "लोहा", "धातु"],
    },
    "GLASS_BOTTLE": {
        "label": "Glass bottle or jar",
        "disposal": ["Empty and rinse it.", "Keep it whole; wrap it if broken and label it.",
                     "Put it in dry waste separately from other items."],
        "recycling": "Recyclable when whole and clean.",
        "keywords": ["glass", "jar", "glass bottle", "काँच", "कांच"],
    },
    "FOOD_LEFTOVERS": {
        "label": "Food leftovers",
        "disposal": ["Drain extra liquid.", "Put it in wet waste or a compost bin."],
        "recycling": "Not recyclable; it can be composted or turned into biogas.",
        "keywords": ["food", "leftover", "rice", "roti", "curry", "खाना", "बचा खाना"],
    },
    "VEGETABLE_PEELS": {
        "label": "Vegetable or fruit peels",
        "disposal": ["Put them in wet waste or a compost bin."],
        "recycling": "Not recyclable; excellent for compost.",
        "keywords": ["peel", "peels", "vegetable", "fruit", "banana", "onion", "छिलके", "सब्ज़ी", "फल"],
    },
    "TEA_LEAVES": {
        "label": "Tea leaves / coffee grounds",
        "disposal": ["Drain them.", "Put them in wet waste or compost."],
        "recycling": "Not recyclable; good for compost.",
        "keywords": ["tea", "coffee", "चायपत्ती", "चाय"],
    },
    "GARDEN_WASTE": {
        "label": "Leaves and garden waste",
        "disposal": ["Put small amounts in wet waste or compost them.",
                     "For large amounts, ask your local body about garden waste collection."],
        "recycling": "Not recyclable; good for compost (as 'browns').",
        "keywords": ["leaves", "grass", "flowers", "garden", "पत्ते", "फूल"],
    },
    "DIAPER": {
        "label": "Used diaper",
        "disposal": ["Wrap it in newspaper or its own pouch.", "Keep it separate and hand it over as sanitary waste."],
        "recycling": "Not recyclable.",
        "keywords": ["diaper", "nappy", "डायपर"],
    },
    "SANITARY_PAD": {
        "label": "Sanitary pad",
        "disposal": ["Wrap it in paper or the pouch provided.", "Hand it over as sanitary waste."],
        "recycling": "Not recyclable.",
        "keywords": ["pad", "sanitary", "tampon", "पैड", "सैनिटरी"],
    },
    "BATTERY": {
        "label": "Battery",
        "disposal": ["Tape the terminals of lithium batteries.", "Keep it in a closed box, away from heat.",
                     "Give it to special care waste collection or a battery take-back point."],
        "recycling": "Recyclable only through authorised collection; never put it in normal bins.",
        "keywords": ["battery", "batteries", "cell", "बैटरी"],
    },
    "E_WASTE": {
        "label": "Electronic waste",
        "disposal": ["Delete personal data from phones and computers.", "Do not break or burn it.",
                     "Give it to an authorised e-waste collector or a take-back programme."],
        "recycling": "Recyclable through authorised e-waste recyclers.",
        "keywords": ["phone", "charger", "cable", "laptop", "electronic", "e-waste", "मोबाइल", "चार्जर"],
    },
    "MEDICINES": {
        "label": "Medicines",
        "disposal": ["Do not flush them or throw them loose.", "Keep them in their packaging.",
                     "Give them to special care waste collection or a pharmacy take-back."],
        "recycling": "Not recyclable.",
        "keywords": ["medicine", "tablet", "syrup", "pills", "दवा", "दवाई", "दवाइयाँ"],
    },
    "PAINT_CHEMICAL_CAN": {
        "label": "Paint or chemical container",
        "disposal": ["Keep the lid closed.", "Do not pour leftovers into drains.",
                     "Hand it over as special care waste."],
        "recycling": "Not recyclable through normal dry waste.",
        "keywords": ["paint", "chemical", "pesticide", "thinner", "पेंट"],
    },
    "CFL_BULB": {
        "label": "CFL bulb or tube light",
        "disposal": ["Do not break it (it contains mercury).", "Wrap it and hand it over as special care waste."],
        "recycling": "Recyclable only through authorised collection.",
        "keywords": ["bulb", "cfl", "tube light", "tubelight", "बल्ब"],
    },
}

# Options shown when the scanner is unsure ("What is it mainly made of?").
CLARIFY_OPTIONS = {
    "en": ["Food or plant waste", "Plastic", "Paper or cardboard", "Metal", "Glass",
           "Diaper or sanitary item", "Battery, electronic or medicine"],
    "hi": ["खाना या पौधों का कचरा", "प्लास्टिक", "कागज़ या गत्ता", "धातु", "काँच",
           "डायपर या सैनिटरी सामान", "बैटरी, इलेक्ट्रॉनिक या दवा"],
}
CLARIFY_QUESTION = {
    "en": "I'm not sure what this is. What is it mainly made of?",
    "hi": "मुझे पक्का नहीं पता कि यह क्या है। यह मुख्य रूप से किस चीज़ से बना है?",
}
# Clarification option → material (sample mode and as a hint for the AI).
OPTION_TO_MATERIAL = {
    0: "FOOD_LEFTOVERS", 1: "RIGID_PLASTIC", 2: "MIXED_PAPER", 3: "IRON_STEEL", 4: "GLASS_BOTTLE",
    5: "DIAPER", 6: "BATTERY",
}
