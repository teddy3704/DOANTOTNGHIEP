import 'package:flutter/material.dart';

/// A short task heading with guidance available when the reader needs it.
class ScreenIntro extends StatelessWidget {
  final String question;

  /// Retained for existing callers; comparisons are no longer shown in the UI.
  final String lmsDiff;
  final String detail;
  const ScreenIntro({
    super.key,
    required this.question,
    required this.lmsDiff,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            question,
            key: const Key('screen-question'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (detail.trim().isNotEmpty)
          IconButton(
            key: const Key('screen-help'),
            tooltip: 'Hướng dẫn',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Cách sử dụng'),
                content: SingleChildScrollView(child: Text(detail)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Đã hiểu'),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

abstract final class Intros {
  static const overview = ScreenIntro(
    question: 'Việc ưu tiên và học phần cần chú ý',
    lmsDiff: '',
    detail:
        'Mở một việc để xem hạn nộp và cách thực hiện. Mức cảnh báo của học phần dựa trên bài quá hạn, '
        'thời gian chưa nộp bài và tiến độ đã ghi nhận. Xem lý do để chọn việc cần làm; '
        'cảnh báo chỉ hỗ trợ theo dõi, không thay thế kết quả học tập chính thức.',
  );
  static const target = ScreenIntro(
    question: 'Đặt mục tiêu cho các bài còn lại',
    lmsDiff: '',
    detail:
        'Chọn học phần và điểm mục tiêu để xem điểm trung bình cần đạt ở các bài còn lại. '
        'Kết quả dựa trên điểm đã chấm và trọng số có trên LMS. Mở Cách tính để kiểm tra dữ liệu; '
        'nếu thiếu điểm hoặc trọng số, cần đối chiếu với giảng viên trước khi lập kế hoạch.',
  );
  static const gpa = ScreenIntro(
    question: 'Theo dõi điểm và dự kiến GPA',
    lmsDiff: '',
    detail:
        'Chọn học kỳ để xem học phần và điểm đã có. Dùng mô phỏng để thử điểm mục tiêu và xem GPA dự kiến. '
        'Phân biệt điểm đã ghi nhận với điểm dự kiến; kết quả mô phỏng không thay đổi bảng điểm chính thức.',
  );
  static const support = ScreenIntro(
    question: 'Sinh viên cần hỗ trợ',
    lmsDiff: '',
    detail:
        'Chọn lớp học phần, xem lý do từng sinh viên cần hỗ trợ rồi mở hồ sơ để đối chiếu tiến độ. '
        'Kiểm tra và chỉnh nội dung lời nhắc trước khi gửi. Mức cảnh báo là gợi ý hỗ trợ, '
        'không phải kết luận về năng lực sinh viên.',
  );
  static const advisor = ScreenIntro(
    question: 'Theo dõi lớp cố vấn',
    lmsDiff: '',
    detail:
        'Chọn lớp cố vấn để xem GPA học kỳ, GPA tích lũy và điểm rèn luyện từ Portal, '
        'kèm mức cảnh báo ở các học phần bạn dạy trên LMS. Lọc Cần quan tâm để xem sinh viên có GPA dưới 2,0, '
        'xếp loại Yếu/Kém, rèn luyện thấp hoặc chưa có điểm. Chưa có điểm không đồng nghĩa với học yếu.',
  );
  static const analytics = ScreenIntro(
    question: 'Tình hình lớp học phần',
    lmsDiff: '',
    detail:
        'Chọn lớp để xem tiến độ, điểm đã chấm, bài quá hạn và bài kiểm tra. '
        'Chạm một nhóm để xem các sinh viên tương ứng, sau đó mở hồ sơ để kiểm tra chi tiết.',
  );
  static const forecast = ScreenIntro(
    question: 'Theo dõi mục tiêu qua môn',
    lmsDiff: '',
    detail:
        'Chọn lớp để xem điểm sinh viên cần đạt ở các bài còn lại, dựa trên điểm đã chấm và trọng số trên LMS. '
        'Mở từng nhóm để xem chi tiết. Đây là dự kiến để hỗ trợ học tập, chưa phải kết quả qua môn chính thức.',
  );
}
