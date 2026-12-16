import requests
from bs4 import BeautifulSoup
import pandas as pd
import time
import os
import re

BASE_URL = "https://www.catholic.org/saints/saint.php?saint_id={}"
START_ID = 1
END_ID = 7740  # approximate max ID
OUTPUT_FILE = "catholic_saints.xlsx"
IMAGE_DIR = "saint_images"
CHECKPOINT_INTERVAL = 100  # save every 100 saints

os.makedirs(IMAGE_DIR, exist_ok=True)

def sanitize_filename(name):
    return re.sub(r'[\\/*?:"<>|]', "", name)

def parse_saint_page(saint_id):
    url = BASE_URL.format(saint_id)
    response = requests.get(url)
    if response.status_code != 200:
        print(f"Failed to fetch saint ID {saint_id}")
        return None

    soup = BeautifulSoup(response.content, "html.parser")

    # Name
    name_tag = soup.find("h1", class_="page-title")
    name = name_tag.get_text(strip=True) if name_tag else f"Saint {saint_id}"

    # Facts container
    facts_container = soup.find("div", id="saintYoutube")
    feastday = birth = death = patron = "N/A"
    if facts_container:
        feastday_tag = facts_container.find("a", href="/saints/f_day/")
        if feastday_tag and feastday_tag.next_sibling:
            feastday = feastday_tag.next_sibling.strip()
        patron_tag = facts_container.find("a", href="/saints/patron.php")
        if patron_tag and patron_tag.next_sibling:
            patron = patron_tag.next_sibling.strip()
        text = facts_container.get_text(separator="\n")
        for line in text.splitlines():
            line = line.strip()
            if line.startswith("Birth:"):
                birth = line.replace("Birth:", "").strip()
            elif line.startswith("Death:"):
                death = line.replace("Death:", "").strip()

    # Description and image
    content_container = soup.find("div", id="saintContent")
    description = ""
    image_url = ""
    if content_container:
        img_tag = content_container.find("img")
        if img_tag:
            image_url = img_tag.get("data-src") or img_tag.get("src") or ""
            if image_url.startswith("/"):
                image_url = "https://www.catholic.org" + image_url
        paragraphs = content_container.find_all("p")
        description_texts = [p.get_text(strip=True) for p in paragraphs if p.get_text(strip=True)]
        description = " ".join(description_texts)

    return {
        "ID": saint_id,
        "Name": name,
        "Feastday": feastday,
        "Birth": birth,
        "Death": death,
        "Patron": patron,
        "Image_URL": image_url,
        "Description": description
    }

def download_image(url, saint_id, name):
    if not url:
        return ""
    try:
        resp = requests.get(url)
        if resp.status_code == 200:
            ext = url.split(".")[-1].split("?")[0]
            safe_name = sanitize_filename(name)
            filename = f"{saint_id}_{safe_name}.{ext}"
            filepath = os.path.join(IMAGE_DIR, filename)
            with open(filepath, "wb") as f:
                f.write(resp.content)
            return filename  # only return filename for Excel reference
    except Exception as e:
        print(f"Error downloading image {url}: {e}")
    return ""

def load_existing_data():
    if os.path.exists(OUTPUT_FILE):
        try:
            df = pd.read_excel(OUTPUT_FILE)
            if "ID" in df.columns:
                last_id = df["ID"].max()
                print(f"Resuming from ID {last_id + 1}")
                return df, last_id + 1
        except:
            pass
    return pd.DataFrame(columns=["ID","Name","Feastday","Birth","Death","Patron","Description","Image"]), START_ID

def main():
    df, current_id = load_existing_data()

    for saint_id in range(current_id, END_ID + 1):
        print(f"Parsing saint ID {saint_id}...")
        try:
            data = parse_saint_page(saint_id)
            if data:
                # Download image
                image_filename = download_image(data["Image_URL"], data["ID"], data["Name"])
                data["Image"] = image_filename
                # Append row
                df = pd.concat([df, pd.DataFrame([{
                    "ID": data["ID"],
                    "Name": data["Name"],
                    "Feastday": data["Feastday"],
                    "Birth": data["Birth"],
                    "Death": data["Death"],
                    "Patron": data["Patron"],
                    "Description": data["Description"],
                    "Image": data["Image"]
                }])], ignore_index=True)
        except Exception as e:
            print(f"Error parsing saint ID {saint_id}: {e}")

        # Checkpoint save
        if saint_id % CHECKPOINT_INTERVAL == 0:
            df.to_excel(OUTPUT_FILE, index=False)
            print(f"Checkpoint: saved up to ID {saint_id}")

        time.sleep(0.2)

    # Final save
    df.to_excel(OUTPUT_FILE, index=False)
    print(f"Finished scraping. Saved {len(df)} saints to {OUTPUT_FILE}")

if __name__ == "__main__":
    main()
