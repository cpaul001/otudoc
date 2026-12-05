import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class NewsArticle {
  final String title;
  final String url;
  final String imageUrl;

  const NewsArticle({
    required this.title,
    required this.url,
    required this.imageUrl,
  });

  factory NewsArticle.fromJson(Map<String, dynamic> json) {
    return NewsArticle(
      title: (json['title'] ?? '').toString().trim(),
      url: (json['url'] ?? '').toString().trim(),
      imageUrl: (json['imageUrl'] ?? json['image_url'] ?? '').toString().trim(),
    );
  }
}

Widget newsPicture(String url, {double? height, BoxFit fit = BoxFit.cover}) {
  return Image.network(
    url,
    width: double.infinity,
    height: height,
    fit: fit,
    loadingBuilder: (context, child, progress) {
      if (progress == null) return child;
      final total = progress.expectedTotalBytes;
      return Center(
        child: CircularProgressIndicator(
          value: total == null ? null : progress.cumulativeBytesLoaded / total,
        ),
      );
    },
    errorBuilder: (context, error, stack) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image, size: 40),
            Text('Could not load this picture'),
          ],
        ),
      );
    },
  );
}

class NewsFeedScreen extends StatefulWidget {
  const NewsFeedScreen({super.key});

  @override
  State<NewsFeedScreen> createState() => _NewsFeedScreenState();
}

class _NewsFeedScreenState extends State<NewsFeedScreen> {
  static const _feedUrl =
      'https://raw.githubusercontent.com/cpaul001/otudoc/news-data/news.json';

  late Future<List<NewsArticle>> _articles = _fetchArticles();
  bool _loading = true;

  Future<List<NewsArticle>> _fetchArticles() async {
    try {
      final res = await http.get(Uri.parse(_feedUrl));
      if (res.statusCode != 200) {
        throw Exception('Failed to load news (${res.statusCode})');
      }
      final decoded = jsonDecode(res.body);
      final raw = decoded is List
          ? decoded
          : (decoded is Map<String, dynamic>
              ? decoded['articles'] as List<dynamic>? ?? const []
              : const []);

      return raw
          .whereType<Map<String, dynamic>>()
          .map(NewsArticle.fromJson)
          .where((a) => a.title.isNotEmpty && a.url.isNotEmpty)
          .take(20)
          .toList();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _refresh() {
    setState(() {
      _loading = true;
      _articles = _fetchArticles();
    });
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open link')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('News Feed'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _refresh,
          ),
        ],
      ),
      body: FutureBuilder<List<NewsArticle>>(
        future: _articles,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _refresh,
                child: const Text('Could not load news. Retry'),
              ),
            );
          }

          final articles = snapshot.data ?? const <NewsArticle>[];
          if (articles.isEmpty) {
            return Center(
              child: TextButton(
                onPressed: _refresh,
                child: const Text('No news available. Retry'),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: articles.length,
            itemBuilder: (context, index) {
              final article = articles[index];
              final card = Card(
                clipBehavior: Clip.antiAlias,
                margin: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => _openUrl(article.url),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (article.imageUrl.isNotEmpty)
                        SizedBox(
                          width: double.infinity,
                          height: 160,
                          child: newsPicture(article.imageUrl, height: 160),
                        ),
                      ListTile(
                        title: Text(
                          article.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: const Icon(Icons.open_in_new),
                      ),
                    ],
                  ),
                ),
              );
              return index == 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text('Latest', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                        card,
                      ],
                    )
                  : card;
            },
          );
        },
      ),
    );
  }
}