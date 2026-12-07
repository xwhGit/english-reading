import 'package:integration_test/integration_test.dart';

import 'animation_flow_test.dart' as animation;
import 'article_detail_flow_test.dart' as detail;
import 'article_list_flow_test.dart' as list;
import 'auth_flow_test.dart' as auth;
import 'offline_flow_test.dart' as offline;
import 'reading_progress_flow_test.dart' as progress;
import 'vocabulary_flow_test.dart' as vocabulary;

/// 全量回归入口：只构建/安装一次 APK，四个用例在同一个应用进程中依次运行。
/// 日常改哪块就跑对应单文件，提交前用这个文件做一次全量。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  animation.defineAnimationFlowTests();
  list.defineArticleListFlowTests();
  detail.defineArticleDetailFlowTests();
  auth.defineAuthFlowTests();
  progress.defineReadingProgressFlowTests();
  vocabulary.defineVocabularyFlowTests();
  offline.defineOfflineFlowTests();
}
