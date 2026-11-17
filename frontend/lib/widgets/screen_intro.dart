import 'package:flutter/material.dart';

import '../core/app_settings.dart';

/// GỌN: đầu mỗi màn nổi bật — câu hỏi mà màn trả lời, và một dòng "Khác LMS" có ⓘ (ẩn được trong Cá nhân › Cài đặt).
/// Câu chữ khớp docs/DIEM_MOI_SO_VOI_MOODLE.md. Chạm ⓘ để đọc giải thích dài.
class ScreenIntro extends StatelessWidget {
  final String question;
  final String lmsDiff;
  final String detail;
  const ScreenIntro({
    super.key,
    required this.question,
    required this.lmsDiff,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            key: const Key('screen-question'),
            style: theme.textTheme.titleMedium,
          ),
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.showLmsDiff,
            builder: (context, show, _) => !show
                ? const SizedBox.shrink()
                : InkWell(
                    key: const Key('lms-diff'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: const Text('Khác LMS ở đâu'),
                        content: Text(
                          '$detail\n\nCó thể ẩn dòng này trong Cá nhân › Cài đặt.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(d),
                            child: const Text('Đã hiểu'),
                          ),
                        ],
                      ),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Khác LMS: $lmsDiff',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Câu hỏi và dòng "Khác LMS" của năm màn nổi bật (một chỗ, dễ đối chiếu với tài liệu).
abstract final class Intros {
  static const overview = ScreenIntro(
    question: 'Hôm nay tôi cần làm gì, và có học phần nào đang gặp nguy cơ?',
    lmsDiff: 'LMS không cho bạn biết học phần nào đang nguy cơ và vì sao.',
    detail:
        'Ứng dụng tính mức cảnh báo Xanh, Vàng, Đỏ bằng quy tắc công khai từ bài quá hạn, số ngày chưa nộp bài và '
        'tiến độ, rồi chỉ ra việc nào giúp lên mức tốt hơn. LMS chỉ có danh sách việc theo hạn.',
  );
  static const target = ScreenIntro(
    question: 'Tôi cần bao nhiêu điểm ở các bài còn lại để qua môn?',
    lmsDiff: 'LMS chỉ hiện điểm từng bài, không tính điểm bạn cần đạt.',
    detail:
        'Ứng dụng lấy điểm đã có nhân trọng số trên LMS của từng bài, rồi tính ngược điểm trung bình cần ở các bài '
        'còn lại để qua môn hoặc đạt 70, 80, 90%. Mục "Cách tính" ghi từng bước.',
  );
  static const gpa = ScreenIntro(
    question:
        'GPA của tôi sẽ ra sao, và học kỳ này tôi học những học phần nào?',
    lmsDiff:
        'Portal chỉ có GPA đã chốt; ứng dụng ghép với điểm đang học trên LMS.',
    detail:
        'Ứng dụng ghép bảng điểm Portal với các lớp trên LMS theo từng học kỳ, rồi tính GPA dự kiến theo đúng cách '
        'Portal tính GPA tích lũy (chỉ học phần đạt, học lại lấy lần cao nhất).',
  );
  static const support = ScreenIntro(
    question: 'Sinh viên nào cần giúp, và vì sao?',
    lmsDiff: 'LMS không nêu lý do và không soạn sẵn lời nhắc.',
    detail:
        'LMS có mô hình dự đoán nếu quản trị viên bật và cấu hình, nhưng không ghi điểm cộng theo từng dấu hiệu. '
        'Ở đây mỗi sinh viên có lý do cụ thể, đề xuất hỗ trợ và lời nhắc soạn sẵn.',
  );
  static const advisor = ScreenIntro(
    question: 'Lớp cố vấn của tôi học thế nào, em nào cần quan tâm?',
    lmsDiff:
        'LMS và Portal tách rời; ở đây điểm Portal của lớp đi cùng mức cảnh báo trên LMS.',
    detail:
        'Mỗi sinh viên có GPA học kỳ, GPA tích lũy và điểm rèn luyện từ Portal, kèm mức cảnh báo ở các học phần '
        'bạn dạy trên LMS. "Cần quan tâm": GPA dưới 2,0, xếp loại Yếu/Kém, rèn luyện thấp hoặc chưa có điểm.',
  );
  static const analytics = ScreenIntro(
    question: 'Lớp học phần của tôi đang học thế nào?',
    lmsDiff:
        'LMS có nhật ký và điểm từng bài, không tổng hợp tình hình cả lớp.',
    detail:
        'Ứng dụng gộp mức cảnh báo, tiến độ, điểm đã chấm, bài quá hạn và bài kiểm tra của cả lớp vào một màn; chạm '
        'một dòng để xem đúng các sinh viên đó.',
  );
  static const forecast = ScreenIntro(
    question: 'Sinh viên nào có khả năng không qua môn?',
    lmsDiff: 'LMS không dự báo khả năng qua môn.',
    detail:
        'Ứng dụng chia lớp theo điểm cần ở các bài còn lại để qua môn, dựa trên điểm đã chấm và trọng số trên LMS.',
  );
}
