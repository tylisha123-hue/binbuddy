"""Curated waste-management knowledge used to ground the chatbot.

Rules for editing:
* Keep each entry short, factual and practical.
* scope="general" = general guidance valid across India.
* scope="municipal" = a specific city's rule. ONLY add one with a named, checkable
  source (city corporation notice/website). Never invent local rules, fines or phone numbers.
"""

SWM_RULES_2026 = "Solid Waste Management Rules, 2026 (MoEFCC, Government of India)"
SWM_RULES_2026_URL = "https://www.pib.gov.in/PressReleasePage.aspx?PRID=2246814"
GENERAL = "BinBuddy curated general guidance"

KNOWLEDGE = [
    {
        "title": "The four waste streams in India",
        "source_name": SWM_RULES_2026,
        "source_url": SWM_RULES_2026_URL,
        "content": (
            "India's Solid Waste Management Rules, 2026 (in force from 1 April 2026) require "
            "households to separate waste at source into four streams: wet waste (food and "
            "other biodegradable waste), dry waste (plastic, paper, metal, glass and other "
            "non-biodegradable material), sanitary waste (used diapers, sanitary pads and "
            "similar items) and special care waste (household hazardous items such as "
            "batteries, medicines, paint and chemical containers, bulbs and e-waste). "
            "These rules replaced the 2016 rules, which used three streams. Collection "
            "arrangements and bin colours can differ by city, so follow your local body's system."
        ),
    },
    {
        "title": "What goes in wet waste",
        "source_name": GENERAL,
        "content": (
            "Wet waste is biodegradable: vegetable and fruit peels, leftover cooked food, tea "
            "leaves and coffee grounds, eggshells, flowers and garden leaves. Drain extra liquid "
            "before putting it in the bin. Do not put plastic bags, packaging, diapers or "
            "batteries in wet waste. Wet waste can be composted at home or given to municipal "
            "collection for composting or biogas."
        ),
    },
    {
        "title": "Home composting basics",
        "source_name": GENERAL,
        "content": (
            "To compost at home, use a pot, bin or pit with air holes. Add kitchen scraps "
            "(greens) and an equal amount of dry leaves, sawdust or shredded cardboard "
            "(browns). Keep it moist like a wrung-out sponge and mix it every few days. "
            "Avoid large amounts of meat, dairy and oily food in simple home composters "
            "because they smell and attract pests. Compost is usually ready in several weeks "
            "when it is dark, crumbly and smells like soil."
        ),
    },
    {
        "title": "Dry waste: keep it clean and dry",
        "source_name": GENERAL,
        "content": (
            "Dry waste includes plastic, paper, cardboard, metal, glass and cloth. Keep it clean "
            "and dry so it can be sorted and recycled: empty and rinse containers, flatten boxes "
            "and keep paper away from wet waste. Dry does not always mean recyclable; some dry "
            "items have little or no recycling value (see 'Hard-to-recycle items')."
        ),
    },
    {
        "title": "Usually recyclable dry items",
        "source_name": GENERAL,
        "content": (
            "Items that are usually recyclable in India when clean: PET plastic bottles, hard "
            "plastic containers (such as HDPE), newspaper, office paper, books and notebooks, "
            "cardboard boxes, aluminium and steel cans, other metal scrap and glass bottles "
            "and jars. Scrap dealers (kabadiwalas) often buy these when they are clean and "
            "sorted by material."
        ),
    },
    {
        "title": "Hard-to-recycle items",
        "source_name": GENERAL,
        "content": (
            "Some dry items are hard to recycle and often end up in landfills or are used as "
            "fuel: multi-layer packaging (chips and snack packets, many shiny wrappers), "
            "thermocol, very thin plastic film, paper cups and plates with plastic lining, and "
            "paper soiled with food or oil. Tetra Pak cartons are recyclable only where special "
            "facilities exist. Still put them in dry waste (not wet waste), keep them clean, "
            "and reduce their use where possible."
        ),
    },
    {
        "title": "Plastic bottles (PET)",
        "source_name": GENERAL,
        "content": (
            "Plastic water and soft-drink bottles are usually PET and are widely recycled. Empty "
            "them, rinse if needed, crush them to save space and keep the cap on or collect caps "
            "separately. Put them in dry waste or sell them to a scrap dealer with other clean plastics."
        ),
    },
    {
        "title": "Food-contaminated and mixed items",
        "source_name": GENERAL,
        "content": (
            "Items made of more than one material or dirty with food need separation first. "
            "Scrape food into wet waste, rinse containers, and split parts where you can (for "
            "example the clean lid of a pizza box can go with dry paper). Greasy paper or "
            "cardboard that cannot be cleaned is not recyclable; many cities accept it with wet "
            "waste for composting, otherwise put it in dry waste. Follow your local body's rule."
        ),
    },
    {
        "title": "Sanitary waste",
        "source_name": SWM_RULES_2026,
        "source_url": SWM_RULES_2026_URL,
        "content": (
            "Sanitary waste includes used diapers, sanitary pads, tampons and similar items. "
            "Wrap them securely in newspaper or the pouch provided by the manufacturer, keep "
            "them separate from wet and dry waste, and hand them over as sanitary waste. Proper "
            "wrapping protects waste workers' health."
        ),
    },
    {
        "title": "Special care (household hazardous) waste",
        "source_name": SWM_RULES_2026,
        "source_url": SWM_RULES_2026_URL,
        "content": (
            "Special care waste includes batteries, expired medicines, paint and chemical "
            "containers, pesticide cans, CFL bulbs and tube lights, thermometers and e-waste. "
            "Never mix it with other waste or burn it. Store it separately in a closed box and "
            "give it to the special care collection of your local body or a designated "
            "collection point."
        ),
    },
    {
        "title": "Batteries",
        "source_name": GENERAL,
        "content": (
            "Do not throw batteries in wet or dry bins: they can leak harmful chemicals, and "
            "lithium batteries can start fires in garbage trucks and dumps. Tape the terminals of "
            "lithium batteries, keep used batteries in a closed box and give them to special care "
            "waste collection, a battery shop take-back or an authorised collection point."
        ),
    },
    {
        "title": "E-waste",
        "source_name": "E-Waste (Management) Rules, 2022 (MoEFCC)",
        "content": (
            "Old phones, chargers, cables, laptops and other electronic items are e-waste. Do not "
            "break them open or burn them. Give them to an authorised e-waste collection centre, "
            "a recycler, or a manufacturer or retailer take-back programme. Delete personal data "
            "from phones and computers first."
        ),
    },
    {
        "title": "Expired medicines and sharps",
        "source_name": GENERAL,
        "content": (
            "Do not flush medicines or throw them loose in the bin. Keep expired medicines in "
            "their packaging and give them to special care waste collection or a pharmacy "
            "take-back where available. Put used needles and blades in a hard, closed container, "
            "label it, and ask your local body, clinic or pharmacy how to hand it over."
        ),
    },
    {
        "title": "Broken glass",
        "source_name": GENERAL,
        "content": (
            "Wrap broken glass in thick paper or put it in a box, write 'broken glass' on it and "
            "hand it over separately from other dry waste, so waste workers do not get hurt. "
            "Whole glass bottles and jars are recyclable."
        ),
    },
    {
        "title": "Single-use plastic ban",
        "source_name": "Plastic Waste Management (Amendment) Rules, 2021 (MoEFCC)",
        "content": (
            "India banned many single-use plastic items from 1 July 2022, such as plastic "
            "earbuds, plastic sticks for balloons and sweets, plastic cutlery, straws and "
            "thermocol decorations. Plastic carry bags thinner than 120 microns are also banned. "
            "Carry a cloth bag and a steel bottle to avoid single-use plastic."
        ),
    },
    {
        "title": "Selling recyclables to scrap dealers",
        "source_name": GENERAL,
        "content": (
            "Kabadiwalas and scrap shops pay more for recyclables that are clean, dry and sorted "
            "by material (paper, cardboard, PET bottles, metal). Prices change by city, season and "
            "quality, so prices shown in BinBuddy are estimates, not guaranteed offers."
        ),
    },
    {
        "title": "Reduce and reuse first",
        "source_name": GENERAL,
        "content": (
            "The best waste is the waste never created. Refuse items you do not need, reuse jars, "
            "bags and boxes, repair things before replacing them, buy in bulk with your own "
            "containers and donate clothes and books. Recycling comes after reducing and reusing."
        ),
    },
    {
        "title": "Why separating waste matters",
        "source_name": GENERAL,
        "content": (
            "When waste is separated at home, wet waste becomes compost or biogas, dry waste can "
            "be recycled, and hazardous items are handled safely. Mixed waste mostly goes to "
            "landfills or open dumps, where it causes bad smells, fires, water pollution and "
            "health risks for waste workers. Do not burn waste: it releases toxic smoke."
        ),
    },
]
