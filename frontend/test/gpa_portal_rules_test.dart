import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/core/gpa_simulator.dart';
import 'package:lms_mobile_app/models/portal.dart';

/// Owner 13/11: mô phỏng GPA theo đúng cách Portal tính GPA tích lũy. Số giả định, không phải điểm của ai.
void main() {
  const bands = [
    GradeBand('Xuất sắc', 3.6),
    GradeBand('Giỏi', 3.2),
    GradeBand('Khá', 2.5),
    GradeBand('Trung bình', 2.0),
  ];
  const conversion = [
    LetterGrade('A', 8.5, 4.0),
    LetterGrade('B', 7.0, 3.0),
    LetterGrade('C', 5.5, 2.0),
    LetterGrade('D', 4.0, 1.0),
    LetterGrade('F', 0, 0.0),
  ];
  // GPA 2,00 trên 100 tín chỉ (200 điểm tín chỉ); đang học 8 + 10 tín chỉ mới và học cải thiện 4 tín chỉ (cũ D).
  final e = GpaSimulator(gpa: 2.0, credits: 100, remainingCredits: 18, bands: bands, conversion: conversion);

  test('học phần chọn F không vào mẫu số (chỉ học phần đạt được tích lũy)', () {
    final f = e.simulate(const [(8, 'F')]);
    expect(f.projectedGpa, closeTo(2.0, 1e-9));
    expect(f.countedCredits, 100);
    expect(f.remainingCredits, 10, reason: 'học phần đã có điểm thì không còn là phần còn lại');
    final b = e.simulate(const [(8, 'B')]);
    expect(b.projectedGpa, closeTo((200 + 24) / 108, 1e-9));
  });

  test('học cải thiện chỉ thay điểm cũ khi cao hơn, không cộng tín chỉ', () {
    final better = e.simulate(const [], improvements: const [(4, 'B', 1.0)]);
    expect(better.projectedGpa, closeTo((200 + 8) / 100, 1e-9));
    expect(better.countedCredits, 100);
    final worse = e.simulate(const [], improvements: const [(4, 'F', 1.0)]);
    expect(worse.projectedGpa, closeTo(2.0, 1e-9));
  });

  test('điểm cần cho xếp loại sau khi chọn: (mức × (C + R) − GPA × C) ÷ R', () {
    final r = e.simulate(const [], improvements: const [(4, 'B', 1.0)]);
    final kha = r.targets.firstWhere((t) => t.band.name == 'Khá');
    expect(kha.needed, closeTo((2.5 * 118 - 208) / 18, 1e-9));
  });
}
