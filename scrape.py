import json
import re
from urllib.parse import urljoin
import requests
from bs4 import BeautifulSoup

BASE_URL = "https://news.ontariotechu.ca"
ARCHIVE_URL = f"{BASE_URL}/archives/"
HEADERS = {"User-Agent": "OTU-Docs/1.0"}

def fetch_latest_articles(limit=20):
    res = requests.get(ARCHIVE_URL, headers=HEADERS, timeout=15)
    res.raise_for_status()
    soup = BeautifulSoup(res.text, "html.parser")

    article_links = []
    seen = set()
    for a in soup.find_all("a", href=True):
        href = a["href"]
        if re.search(r"/archives/\d{4}/\d{2}/[^/]+\.php$", href):
            full_url = urljoin(BASE_URL, href)
            if full_url not in seen:
                seen.add(full_url)
                article_links.append(full_url)
        if len(article_links) >= limit:
            break

    articles = []
    for url in article_links:
        try:
            art_res = requests.get(url, headers=HEADERS, timeout=15)
            art_soup = BeautifulSoup(art_res.text, "html.parser")

            og_title = art_soup.find("meta", property="og:title")
            title = (
                og_title["content"].strip()
                if og_title and og_title.get("content")
                else art_soup.find("h1").get_text(strip=True)
            )

            og_image = art_soup.find("meta", property="og:image")
            image_url = (
                urljoin(BASE_URL, og_image["content"].strip())
                if og_image and og_image.get("content")
                else ""
            )

            text = art_soup.get_text(" ", strip=True)
            date_match = re.search(
                r"(January|February|March|April|May|June|July|August|September|October|November|December)\s+\d{1,2},\s+\d{4}",
                text,
            )
            pub_date = date_match.group(0) if date_match else ""

            articles.append({
                "title": title,
                "date": pub_date,
                "url": url,
                "imageUrl": image_url,
            })
        except Exception as e:
            print(f"Skipping {url}: {e}")

    with open("news.json", "w", encoding="utf-8") as f:
        json.dump(articles, f, indent=2, ensure_ascii=False)

if __name__ == "__main__":
    fetch_latest_articles(20)