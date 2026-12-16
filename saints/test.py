import requests
from bs4 import BeautifulSoup
import csv
import re

URL = "https://en.wikipedia.org/wiki/List_of_Catholic_saints"

headers = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/118.0.5993.118 Safari/537.36"
}

resp = requests.get(URL, headers=headers)
resp.raise_for_status()

soup = BeautifulSoup(resp.text, "html.parser")

# Get the second wikitable
tables = soup.find_all("table", {"class": "wikitable"})
if len(tables) < 2:
    raise ValueError("Couldn't find the second wikitable on the page!")

table = tables[1]
rows = table.find_all("tr")

def clean_brackets(text):
    """Remove all substrings in square brackets."""
    return re.sub(r"\[.*?\]", "", text).strip()

def extract_year(text):
    """Extract the first 3–4 digit number from text as an integer, if any."""
    match = re.search(r"\b(\d{3,4})\b", text)
    return int(match.group(1)) if match else None

with open("saints.csv", mode="w", newline="", encoding="utf-8") as f:
    writer = csv.writer(f)
    writer.writerow(["Name", "Date of birth", "Date of death", "Before 1600?"])

    for row in rows[1:]:  # Skip header row
        cols = row.find_all(["th", "td"])
        if not cols:
            continue

        name = clean_brackets(cols[0].get_text(strip=True))
        dob = cols[1].get_text(strip=True) if len(cols) > 1 else ""
        dod = cols[2].get_text(strip=True) if len(cols) > 2 else ""

        # Extract numeric years
        birth_year = extract_year(dob)
        death_year = extract_year(dod)

        # Determine if either year is before 1600
        before_1600 = "Yes" if (
            (birth_year and birth_year < 1600) or
            (death_year and death_year < 1600)
        ) else "No"

        writer.writerow([name, dob, dod, before_1600])

print("✅ Done! 'saints.csv' has been created and processed.")
