import requests
from bs4 import BeautifulSoup
import csv
import re
import time

BASE_URL = "https://www.medievalist.net/calendar/"
MONTHS = [
    "jan.htm", "feb.htm", "mar.htm", "apr.htm",
    "may.htm", "jun.htm", "jul.htm", "aug.htm",
    "sep.htm", "oct.htm", "nov.htm", "dec.htm"
]

OUTPUT_FILE = "medieval_saints_calendar.csv"

HEADERS = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
                  "AppleWebKit/537.36 (KHTML, like Gecko) "
                  "Chrome/120.0 Safari/537.36",
}


# ---------------------------
# Safe Gender Inference
# ---------------------------
def infer_gender(name, other_info):

    if not name or not name.strip():
        return "Unknown"

    male_titles = [
        "bishop", "abbot", "pope", "priest",
        "confessor", "monk", "archbishop", "martyr"
    ]
    female_titles = [
        "virgin", "abbess", "widow", "nun"
    ]

    text = (name + " " + other_info).lower()

    for title in male_titles:
        if title in text:
            return "Male"

    for title in female_titles:
        if title in text:
            return "Female"

    parts = name.split()
    if not parts:
        return "Unknown"

    first_name = parts[0]

    female_name_endings = ["a", "ia", "ina", "ella"]
    if any(first_name.lower().endswith(end) for end in female_name_endings):
        return "Female"

    return "Male"


# ---------------------------
# Parse one month
# ---------------------------
def parse_month(session, url):
    response = session.get(url, headers=HEADERS, timeout=15)
    response.raise_for_status()

    soup = BeautifulSoup(response.text, "html.parser")

    text = soup.get_text(separator="\n")
    lines = [line.strip() for line in text.split("\n") if line.strip()]

    entries = []
    current_date = None

    for line in lines:

        # Detect date headers (e.g. January 1)
        if re.match(r"^[A-Z][a-z]+ \d{1,2}$", line):
            current_date = line
            continue

        if not current_date:
            continue

        lower_line = line.lower()

        # Skip navigation garbage
        if any(skip in lower_line for skip in [
            "back to list",
            "return home",
            "on to",
            "leap day",
            "see leap day",
            "list of months",
            "home page",
            "calendar index"
        ]):
            continue

        # Skip obvious non-saint lines
        if len(line) < 3:
            continue

        # Require alphabetic character (avoid stray punctuation lines)
        if not re.search(r"[A-Za-z]", line):
            continue

        # Split name / info
        parts = line.split(",", 1)
        name = parts[0].strip()
        other_info = parts[1].strip() if len(parts) > 1 else ""

        if not name:
            continue

        gender = infer_gender(name, other_info)

        entries.append({
            "Date": current_date,
            "Name": name,
            "Lived": "",
            "Gender": gender,
            "Other info": other_info
        })

    return entries


# ---------------------------
# Main
# ---------------------------
def main():
    session = requests.Session()
    all_entries = []

    for month in MONTHS:
        url = BASE_URL + month
        print(f"Parsing {url}")

        try:
            month_entries = parse_month(session, url)
            print(f"  Found {len(month_entries)} entries")
            all_entries.extend(month_entries)
            time.sleep(1)
        except Exception as e:
            print(f"Failed to parse {url}: {e}")

    with open(OUTPUT_FILE, "w", newline="", encoding="utf-8") as csvfile:
        fieldnames = ["Date", "Name", "Lived", "Gender", "Other info"]
        writer = csv.DictWriter(csvfile, fieldnames=fieldnames)

        writer.writeheader()
        writer.writerows(all_entries)

    print("\nExport complete.")
    print(f"Total entries: {len(all_entries)}")
    print(f"Saved to: {OUTPUT_FILE}")


if __name__ == "__main__":
    main()
