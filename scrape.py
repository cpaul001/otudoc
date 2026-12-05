import json
from urllib.parse import urljoin
import requests
from bs4 import BeautifulSoup

BASE_URL = "https://news.ontariotechu.ca/"
HEADERS = {
    "User-Agent": "Mozilla/5.0 (compatible; OntarioTechNewsScraper/1.0)"
}


def scrape_articles():
    resp = requests.get(BASE_URL, headers=HEADERS, timeout=20)
    resp.raise_for_status()

    soup = BeautifulSoup(resp.text, "html.parser")
    articles = []
    seen_urls = set()

    for link in soup.find_all("a", href=True):
        href = link["href"].strip()
        full_url = urljoin(BASE_URL, href)

        if "news.ontariotechu.ca/archives/" not in full_url:
            continue
        clean_path = full_url.split("#")[0].split("?")[0].rstrip("/")
        if clean_path.endswith("/archives") or clean_path.endswith("/archives/index.php"):
            continue
        if full_url in seen_urls:
            continue

        title = " ".join(link.get_text(" ", strip=True).split())
        if len(title) < 10:
            continue

        container = link.find_parent(["article", "div", "li"]) or link
        img = container.find("img")
        image_url = ""
        if img:
            src = img.get("src") or img.get("data-src") or ""
            if src:
                image_url = urljoin(BASE_URL, src.strip())

        seen_urls.add(full_url)
        articles.append({
            "title": title,
            "url": full_url,
            "imageUrl": image_url,
        })

        if len(articles) >= 20:
            break

    print(f"Scraped {len(articles)} articles from {BASE_URL}")
    return articles


def main():
    articles = scrape_articles()
    with open("news.json", "w", encoding="utf-8") as f:
        json.dump(articles, f, indent=2, ensure_ascii=False)
        f.write("\n")


if __name__ == "__main__":
    main()