import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/design_tokens.dart';
import '../../widgets/cute/motion.dart';
import '../../widgets/common/skeleton.dart';

class PrivacyPolicyScreen extends ConsumerStatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  ConsumerState<PrivacyPolicyScreen> createState() =>
      _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends ConsumerState<PrivacyPolicyScreen> {
  String? _content;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final dio = Dio(BaseOptions(baseUrl: AppConstants.apiBaseUrl));
      final res = await dio.get('/settings/privacy_policy');
      setState(() {
        _content = res.data['value'] as String?;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '개인정보처리방침을 불러올 수 없습니다.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('개인정보처리방침')),
      body: _loading
          ? Skeleton.article()
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline, size: 48, color: AppTheme.textHint),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    _error!,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  PressScale(
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          _loading = true;
                          _error = null;
                        });
                        _load();
                      },
                      child: const Text('다시 시도'),
                    ),
                  ),
                ],
              ),
            )
          : Markdown(
              data: _content ?? '',
              padding: const EdgeInsets.all(AppSpace.xl),
              onTapLink: (text, href, title) {
                if (href != null) launchUrl(Uri.parse(href));
              },
              styleSheet: MarkdownStyleSheet(
                h1: TextStyle(
                  fontSize: AppType.heading,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.ink,
                  height: 2,
                ),
                h2: TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.ink,
                  height: 2.5,
                ),
                h3: TextStyle(
                  fontSize: AppType.body,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                  height: 2.2,
                ),
                p: TextStyle(
                  fontSize: AppType.sub,
                  height: 1.8,
                  color: AppTheme.textPrimary,
                ),
                listBullet: TextStyle(
                  fontSize: AppType.sub,
                  height: 1.8,
                  color: AppTheme.textPrimary,
                ),
                a: TextStyle(
                  fontSize: AppType.sub,
                  color: AppTheme.primaryColor,
                  decoration: TextDecoration.underline,
                ),
                h2Padding: const EdgeInsets.only(top: AppSpace.md),
                blockquoteDecoration: BoxDecoration(
                  color: AppTheme.primarySoft,
                  border: Border(
                    left: BorderSide(
                      color: AppTheme.primaryColor.withValues(alpha: 0.4),
                      width: 3,
                    ),
                  ),
                ),
                horizontalRuleDecoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppTheme.borderColor)),
                ),
              ),
            ),
    );
  }
}
