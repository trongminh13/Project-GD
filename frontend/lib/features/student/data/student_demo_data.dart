import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/models/markbook.dart';

/// Nguồn dữ liệu mẫu (demo/adaptive) cho Cổng Học sinh theo 3 cấp học
/// (Tiểu học, THCS, THPT), tách khỏi UI State theo nguyên tắc SRP & DIP.
class StudentDemoData {
  const StudentDemoData._();

  static Map<String, dynamic> buildAdaptiveProfile({
    Map<String, dynamic>? sessionUser,
  }) {
    // sessionUser được truyền vào từ tầng điều phối (DIP).
    if (sessionUser == null) {
      // Mặc định cho Standalone & Widget Tests khi chưa qua màn đăng nhập
      return {
        'id': 1,
        'name': 'Nguyễn Minh Anh',
        'grade': '10',
        'section': 'A1',
        'className': 'Lớp 10A1',
        'rollNo': 'HS001',
        'admissionNumber': 'HS-2026-001',
        'classTeacher': 'Cô Lê Thu Hà',
        'homeroomTeacherName': 'Cô Lê Thu Hà',
        'schoolName': 'Trường THPT Đại Việt',
        'educationLevel': 'HIGH_SCHOOL',
        'educationLevelName': 'THPT',
        'dob': '2010-08-15',
        'dateOfBirth': '15/08/2010',
        'gender': 'Nữ',
        'parentName': 'Nguyễn Văn Hùng',
        'parentPhone': '0910157611',
      };
    }

    final rawGrade = sessionUser['grade']?.toString() ?? '';
    final rawLevel = sessionUser['educationLevel']?.toString() ?? '';
    final username =
        (sessionUser['loginUsername'] ?? sessionUser['username'] ?? '')
            .toString()
            .toLowerCase();

    // 1. Phân loại chuẩn xác theo username, educationLevel hoặc khối lớp cụ thể
    final isSec =
        username.contains('student02') ||
        username.contains('hocsinh2') ||
        username.contains('6a') ||
        rawLevel.toUpperCase().contains('SEC') ||
        RegExp(r'^(6|7|8|9)').hasMatch(rawGrade);

    final isHigh =
        username.contains('student03') ||
        username.contains('hocsinh3') ||
        username.contains('10a') ||
        rawLevel.toUpperCase().contains('HIGH') ||
        rawLevel.toUpperCase().contains('THPT') ||
        RegExp(r'^(10|11|12)').hasMatch(rawGrade);

    final isPrim =
        username.contains('student01') ||
        username.contains('hocsinh1') ||
        username.contains('1a') ||
        rawLevel.toUpperCase().contains('PRIM') ||
        (RegExp(r'^[1-5]').hasMatch(rawGrade) &&
            !RegExp(r'^(10|11|12)').hasMatch(rawGrade));

    if (isSec) {
      return {
        'id': 2,
        'name': sessionUser['name'] ?? 'Trần Bảo Nam',
        'grade': '6',
        'section': 'A',
        'className': 'Lớp 6A',
        'rollNo': 'HS002',
        'admissionNumber': 'STU002',
        'classTeacher': 'Thầy Nguyễn Văn Nam',
        'homeroomTeacherName': 'Thầy Nguyễn Văn Nam',
        'schoolName': 'Trường THCS Đại Việt',
        'educationLevel': 'SECONDARY',
        'educationLevelName': 'THCS',
        'dob': '2015-04-18',
        'dateOfBirth': '18/04/2015',
        'gender': 'Nam',
      };
    } else if (isHigh) {
      return {
        'id': 3,
        'name': sessionUser['name'] ?? 'Lê Hoàng Long',
        'grade': '10',
        'section': 'A1',
        'className': 'Lớp 10A1',
        'rollNo': 'HS003',
        'admissionNumber': 'STU003',
        'classTeacher': 'Cô Lê Thu Hà',
        'homeroomTeacherName': 'Cô Lê Thu Hà',
        'schoolName': 'Trường THPT Đại Việt',
        'educationLevel': 'HIGH_SCHOOL',
        'educationLevelName': 'THPT',
        'dob': '2010-08-15',
        'dateOfBirth': '15/08/2010',
        'gender': 'Nữ',
        'parentName': 'Nguyễn Văn Hùng',
        'parentPhone': '0910157611',
      };
    } else if (isPrim) {
      return {
        'id': 1,
        'name': sessionUser['name'] ?? 'Hoàng Văn Thư',
        'grade': '1',
        'section': 'A',
        'className': 'Lớp 1A',
        'rollNo': 'HS001',
        'admissionNumber': 'STU001',
        'classTeacher': 'Cô Nguyễn Thị Lan',
        'homeroomTeacherName': 'Cô Nguyễn Thị Lan',
        'schoolName': 'Trường Tiểu học Đại Việt',
        'educationLevel': 'PRIMARY',
        'educationLevelName': 'Tiểu học',
        'dob': '2020-10-20',
        'dateOfBirth': '20/10/2020',
        'gender': 'Nam',
      };
    } else {
      // Mặc định cho Standalone & Widget Tests: Cấp 3 THPT
      final level = rawGrade.isNotEmpty
          ? EducationLevelHelper.fromGrade(rawGrade, rawLevel)
          : EducationLevel.highSchool;
      if (level == EducationLevel.secondary) {
        return {
          'id': 2,
          'name': sessionUser['name'] ?? 'Trần Bảo Nam',
          'grade': '6',
          'section': 'A',
          'className': 'Lớp 6A',
          'rollNo': 'HS002',
          'admissionNumber': 'STU002',
          'classTeacher': 'Thầy Nguyễn Văn Nam',
          'homeroomTeacherName': 'Thầy Nguyễn Văn Nam',
          'schoolName': 'Trường THCS Đại Việt',
          'educationLevel': 'SECONDARY',
          'educationLevelName': 'THCS',
          'dob': '2015-04-18',
          'dateOfBirth': '18/04/2015',
          'gender': 'Nam',
        };
      } else if (level == EducationLevel.primary) {
        return {
          'id': 1,
          'name': sessionUser['name'] ?? 'Hoàng Văn Thư',
          'grade': '1',
          'section': 'A',
          'className': 'Lớp 1A',
          'rollNo': 'HS001',
          'admissionNumber': 'STU001',
          'classTeacher': 'Cô Nguyễn Thị Lan',
          'homeroomTeacherName': 'Cô Nguyễn Thị Lan',
          'schoolName': 'Trường Tiểu học Đại Việt',
          'educationLevel': 'PRIMARY',
          'educationLevelName': 'Tiểu học',
          'dob': '2020-10-20',
          'dateOfBirth': '20/10/2020',
          'gender': 'Nam',
        };
      }
      return {
        'id': 1,
        'name': sessionUser['name'] ?? 'Nguyễn Minh Anh',
        'grade': '10',
        'section': 'A1',
        'className': 'Lớp 10A1',
        'rollNo': 'HS001',
        'admissionNumber': 'HS-2026-001',
        'classTeacher': 'Cô Lê Thu Hà',
        'homeroomTeacherName': 'Cô Lê Thu Hà',
        'schoolName': 'Trường THPT Đại Việt',
        'educationLevel': 'HIGH_SCHOOL',
        'educationLevelName': 'THPT',
        'dob': '2010-08-15',
        'dateOfBirth': '15/08/2010',
        'gender': 'Nữ',
        'parentName': 'Nguyễn Văn Hùng',
        'parentPhone': '0910157611',
      };
    }
  }

  static List<Map<String, dynamic>> buildAdaptiveMarks(
    EducationLevel eduLevel,
  ) {
    if (eduLevel == EducationLevel.primary) {
      return [
        {
          'subjectName': 'Tiếng Việt',
          'score': 9.5,
          'maxScore': 10.0,
          'examName': 'Đánh giá định kỳ Giữa kỳ 1',
          'grade': 'Hoàn thành tốt',
        },
        {
          'subjectName': 'Toán học',
          'score': 9.8,
          'maxScore': 10.0,
          'examName': 'Đánh giá định kỳ Giữa kỳ 1',
          'grade': 'Hoàn thành tốt',
        },
        {
          'subjectName': 'Tiếng Anh',
          'score': 9.5,
          'maxScore': 10.0,
          'examName': 'Đánh giá định kỳ Giữa kỳ 1',
          'grade': 'Hoàn thành tốt',
        },
        {
          'subjectName': 'Tự nhiên và Xã hội',
          'score': 9.0,
          'maxScore': 10.0,
          'examName': 'Đánh giá thường xuyên',
          'grade': 'Hoàn thành tốt',
        },
        {
          'subjectName': 'Đạo đức',
          'score': 9.5,
          'maxScore': 10.0,
          'examName': 'Đánh giá thường xuyên',
          'grade': 'Hoàn thành tốt',
        },
      ];
    } else if (eduLevel == EducationLevel.secondary) {
      return [
        {
          'subjectName': 'Toán học',
          'score': 8.5,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Giỏi',
        },
        {
          'subjectName': 'Ngữ văn',
          'score': 8.5,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Giỏi',
        },
        {
          'subjectName': 'Tiếng Anh',
          'score': 9.0,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Xuất sắc',
        },
        {
          'subjectName': 'Khoa học tự nhiên',
          'score': 8.5,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Giỏi',
        },
        {
          'subjectName': 'Lịch sử và Địa lí',
          'score': 8.5,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Giỏi',
        },
      ];
    } else {
      // THPT
      return [
        {
          'subjectName': 'Toán học',
          'score': 9.5,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Xuất sắc',
        },
        {
          'subjectName': 'Ngữ văn',
          'score': 9.0,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Giỏi',
        },
        {
          'subjectName': 'Tiếng Anh',
          'score': 9.8,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Xuất sắc',
        },
        {
          'subjectName': 'Vật lý',
          'score': 9.5,
          'maxScore': 10.0,
          'examName': 'Kiểm tra Giữa kỳ 1',
          'grade': 'Xuất sắc',
        },
        {
          'subjectName': 'Hóa học',
          'score': 9.0,
          'maxScore': 10.0,
          'examName': 'Đánh giá định kỳ',
          'grade': 'Giỏi',
        },
      ];
    }
  }

  static StudentMarkbook buildAdaptiveMarkbook(Map<String, dynamic>? profile) {
    final eduLevel = EducationLevelHelper.fromGrade(
      profile?['grade'],
      profile?['educationLevel'],
    );
    final name = profile?['name']?.toString() ?? 'Nguyễn Minh Anh';
    final className = profile?['className']?.toString() ?? '10A';
    final school = profile?['schoolName']?.toString() ?? 'Trường THPT Đại Việt';
    final admission = profile?['admissionNumber']?.toString() ?? 'HS-2026-001';

    if (eduLevel == EducationLevel.primary) {
      return StudentMarkbook(
        studentId: 101,
        studentName: name,
        studentAdmissionNumber: admission,
        academicYear: '2026-2027',
        educationLevel: 'PRIMARY',
        educationLevelDisplayName: 'Tiểu học',
        className: className,
        schoolName: school,
        overallAvg: 9.2,
        overallClassification: 'Hoàn thành xuất sắc',
        conduct: 'Chăm ngoan, lễ phép',
        subjects: const [
          SubjectMarkbook(
            subjectId: 1,
            subjectName: 'Tiếng Việt',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: [
                'Đọc to, rõ ràng, diễn cảm',
                'Viết chữ đều nét, đúng chính tả',
              ],
              txScores: [9.0, 9.5],
              gkScore: 9.0,
              ckScore: 9.5,
              avg: 9.3,
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: [
                'Đọc hiểu văn bản tốt, chữ viết sạch đẹp',
                'Hoàn thành đầy đủ bài tập luyện từ và câu',
              ],
              txScores: [9.0, 9.5],
              gkScore: 9.5,
              ckScore: 9.5,
              avg: 9.4,
            ),
            yearAvg: 9.4,
          ),
          SubjectMarkbook(
            subjectId: 2,
            subjectName: 'Toán học',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: [
                'Tính toán nhanh, chính xác',
                'Tư duy hình học và logic tốt',
              ],
              txScores: [9.5, 10.0],
              gkScore: 10.0,
              ckScore: 9.5,
              avg: 9.8,
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: [
                'Giải toán có lời văn mạch lạc, chính xác',
              ],
              txScores: [9.5, 9.5],
              gkScore: 9.5,
              ckScore: 10.0,
              avg: 9.7,
            ),
            yearAvg: 9.7,
          ),
          SubjectMarkbook(
            subjectId: 3,
            subjectName: 'Tiếng Anh',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: [
                'Phát âm chuẩn, tự tin giao tiếp',
                'Vốn từ vựng phong phú',
              ],
              txScores: [9.5, 9.0],
              gkScore: 9.5,
              ckScore: 9.5,
              avg: 9.5,
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: [
                'Nghe nói tự nhiên, phản xạ câu ngắn tốt',
              ],
              txScores: [9.0, 9.5],
              gkScore: 9.5,
              ckScore: 9.5,
              avg: 9.4,
            ),
            yearAvg: 9.4,
          ),
          SubjectMarkbook(
            subjectId: 4,
            subjectName: 'Tự nhiên và Xã hội',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Tích cực khám phá môi trường xung quanh'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Hiểu và thực hành tốt kĩ năng giữ gìn vệ sinh, an toàn'],
            ),
          ),
          SubjectMarkbook(
            subjectId: 5,
            subjectName: 'Đạo đức',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Biết yêu thương, chia sẻ cùng bạn bè'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Lễ phép với thầy cô, giúp đỡ bạn trong lớp'],
            ),
          ),
          SubjectMarkbook(
            subjectId: 6,
            subjectName: 'Âm nhạc',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: [
                'Hát đúng nhịp phách, hào hứng tham gia hoạt động nhóm',
              ],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Thể hiện tự tin các bài hát thiếu nhi'],
            ),
          ),
          SubjectMarkbook(
            subjectId: 7,
            subjectName: 'Mĩ thuật',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Tranh vẽ sáng tạo, phối màu tươi sáng'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Khéo tay, hoàn thành tốt sản phẩm thủ công'],
            ),
          ),
          SubjectMarkbook(
            subjectId: 8,
            subjectName: 'Giáo dục thể chất',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Nhanh nhẹn, thực hiện đúng các động tác thể dục'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Tích cực vận động, phối hợp đồng đội tốt'],
            ),
          ),
          SubjectMarkbook(
            subjectId: 9,
            subjectName: 'Hoạt động trải nghiệm',
            academicClassification: 'Hoàn thành tốt (T)',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Tự tin, chủ động trong các hoạt động tập thể'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Chủ động giữ gìn góc học tập và tham gia phong trào lớp'],
            ),
          ),
        ],
      );
    } else if (eduLevel == EducationLevel.secondary) {
      return StudentMarkbook(
        studentId: 202,
        studentName: name,
        studentAdmissionNumber: admission,
        academicYear: '2026-2027',
        educationLevel: 'SECONDARY',
        educationLevelDisplayName: 'THCS',
        className: className,
        schoolName: school,
        overallAvg: 8.6,
        overallClassification: 'Tốt',
        conduct: 'Tốt',
        subjects: const [
          SubjectMarkbook(
            subjectId: 10,
            subjectName: 'Toán học',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 9.0],
              gkScore: 8.0,
              ckScore: 8.5,
              avg: 8.4,
              comments: ['Làm bài cẩn thận, nắm chắc kiến thức số học'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.5, 9.0],
              gkScore: 8.5,
              ckScore: 9.0,
              avg: 8.8,
              comments: ['Tư duy hình học phẳng tiến bộ rõ rệt'],
            ),
            yearAvg: 8.7,
          ),
          SubjectMarkbook(
            subjectId: 11,
            subjectName: 'Ngữ văn',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.0, 8.5],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.4,
              comments: ['Cảm thụ văn học tốt, diễn đạt mạch lạc'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.5, 8.5],
              gkScore: 8.5,
              ckScore: 9.0,
              avg: 8.7,
              comments: ['Viết bài nghị luận chặt chẽ, giàu cảm xúc'],
            ),
            yearAvg: 8.6,
          ),
          SubjectMarkbook(
            subjectId: 12,
            subjectName: 'Tiếng Anh',
            academicClassification: 'Xuất sắc',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 9.0],
              gkScore: 9.0,
              ckScore: 9.0,
              avg: 8.9,
              comments: ['Ngữ pháp vững, kĩ năng nghe đọc rất tốt'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.0, 9.5],
              gkScore: 9.0,
              ckScore: 9.5,
              avg: 9.3,
              comments: ['Giao tiếp tự tin, vốn từ vựng học thuật tốt'],
            ),
            yearAvg: 9.2,
          ),
          SubjectMarkbook(
            subjectId: 13,
            subjectName: 'Khoa học tự nhiên',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.0, 8.5],
              gkScore: 8.0,
              ckScore: 8.5,
              avg: 8.3,
              comments: ['Thực hành thí nghiệm cẩn thận, hiểu bản chất'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.5, 8.5],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.5,
              comments: ['Vận dụng tốt kiến thức Lý - Hóa - Sinh'],
            ),
            yearAvg: 8.4,
          ),
          SubjectMarkbook(
            subjectId: 14,
            subjectName: 'Lịch sử và Địa lí',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 8.5],
              gkScore: 8.0,
              ckScore: 8.5,
              avg: 8.3,
              comments: ['Nắm chắc các mốc lịch sử và kĩ năng đọc bản đồ'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.5, 9.0],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.6,
              comments: ['Phân tích sự kiện và biểu đồ địa lí tốt'],
            ),
            yearAvg: 8.5,
          ),
          SubjectMarkbook(
            subjectId: 15,
            subjectName: 'Tin học',
            academicClassification: 'Xuất sắc',
            semester1: SemesterMark(
              semester: 1,
              txScores: [9.0, 9.5],
              gkScore: 9.0,
              ckScore: 9.5,
              avg: 9.3,
              comments: ['Thao tác thực hành nhanh, tư duy thuật toán tốt'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.0, 9.5],
              gkScore: 9.5,
              ckScore: 9.5,
              avg: 9.4,
              comments: ['Hoàn thành xuất sắc bài thực hành lập trình'],
            ),
            yearAvg: 9.4,
          ),
          SubjectMarkbook(
            subjectId: 16,
            subjectName: 'Giáo dục công dân',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 9.0],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.6,
              comments: ['Nhận thức đúng đắn, ứng xử chuẩn mực'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.0, 9.0],
              gkScore: 8.5,
              ckScore: 9.0,
              avg: 8.8,
              comments: ['Tích cực thảo luận tình huống thực tế'],
            ),
            yearAvg: 8.7,
          ),
          SubjectMarkbook(
            subjectId: 17,
            subjectName: 'Công nghệ',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.0, 8.5],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.4,
              comments: ['Sản phẩm thực hành gọn gàng, đúng yêu cầu'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.5, 8.5],
              gkScore: 8.5,
              ckScore: 9.0,
              avg: 8.7,
              comments: ['Sáng tạo trong thiết kế mô hình kĩ thuật'],
            ),
            yearAvg: 8.6,
          ),
          SubjectMarkbook(
            subjectId: 18,
            subjectName: 'Giáo dục thể chất',
            academicClassification: 'Đạt',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Thể lực tốt, tích cực rèn luyện thân thể'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Đạt chuẩn các nội dung kiểm tra thể lực'],
            ),
          ),
          SubjectMarkbook(
            subjectId: 19,
            subjectName: 'Nghệ thuật (Âm nhạc, Mĩ thuật)',
            academicClassification: 'Đạt',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Tham gia sôi nổi các tiết học thực hành'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Có năng khiếu thẩm mĩ, hoàn thành tốt bài thực hành'],
            ),
          ),
          SubjectMarkbook(
            subjectId: 20,
            subjectName: 'Hoạt động trải nghiệm, hướng nghiệp',
            academicClassification: 'Đạt',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Ý thức trách nhiệm cao với tập thể'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Tích cực tham gia hoạt động hướng nghiệp và câu lạc bộ'],
            ),
          ),
        ],
      );
    } else {
      // HIGH_SCHOOL Cấp 3
      return StudentMarkbook(
        studentId: 303,
        studentName: name,
        studentAdmissionNumber: admission,
        academicYear: '2026-2027',
        educationLevel: 'HIGH_SCHOOL',
        educationLevelDisplayName: 'THPT',
        className: className,
        schoolName: school,
        overallAvg: 9.1,
        overallClassification: 'Tốt (Xuất sắc)',
        conduct: 'Tốt (Xuất sắc)',
        subjects: const [
          SubjectMarkbook(
            subjectId: 21,
            subjectName: 'Toán học',
            academicClassification: 'Xuất sắc',
            semester1: SemesterMark(
              semester: 1,
              txScores: [9.0, 9.5, 9.0],
              gkScore: 9.5,
              ckScore: 9.5,
              avg: 9.4,
              comments: ['Tư duy đại số và hình giải tích rất xuất sắc'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.0, 9.0, 9.5],
              gkScore: 9.0,
              ckScore: 9.0,
              avg: 9.1,
              comments: ['Giải quyết tốt các bài toán phân hóa nâng cao'],
            ),
            yearAvg: 9.2,
          ),
          SubjectMarkbook(
            subjectId: 22,
            subjectName: 'Ngữ văn',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 8.5, 9.0],
              gkScore: 8.5,
              ckScore: 9.0,
              avg: 8.8,
              comments: ['Hành văn lưu loát, lập luận sắc bén'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.5, 8.5, 8.5],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.5,
              comments: ['Cảm thụ văn học sâu sắc, diễn đạt truyền cảm'],
            ),
            yearAvg: 8.6,
          ),
          SubjectMarkbook(
            subjectId: 23,
            subjectName: 'Tiếng Anh',
            academicClassification: 'Xuất sắc',
            semester1: SemesterMark(
              semester: 1,
              txScores: [9.5, 9.5, 10.0],
              gkScore: 9.8,
              ckScore: 9.5,
              avg: 9.7,
              comments: ['Trình độ tiếng Anh vượt trội, IELTS 7.5+ equivalent'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.5, 9.0, 9.5],
              gkScore: 9.0,
              ckScore: 9.5,
              avg: 9.4,
              comments: ['Giao tiếp lưu loát, phát âm chuẩn quốc tế'],
            ),
            yearAvg: 9.5,
          ),
          SubjectMarkbook(
            subjectId: 24,
            subjectName: 'Vật lý',
            academicClassification: 'Xuất sắc',
            semester1: SemesterMark(
              semester: 1,
              txScores: [9.0, 9.5, 9.5],
              gkScore: 9.5,
              ckScore: 9.5,
              avg: 9.4,
              comments: ['Hiểu bản chất hiện tượng vật lý, làm bài chuẩn xác'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.0, 9.0, 9.0],
              gkScore: 9.0,
              ckScore: 9.5,
              avg: 9.1,
              comments: [
                'Kỹ năng thực hành thí nghiệm và bài toán dao động tốt',
              ],
            ),
            yearAvg: 9.2,
          ),
          SubjectMarkbook(
            subjectId: 25,
            subjectName: 'Hóa học',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 9.0, 9.0],
              gkScore: 9.0,
              ckScore: 9.0,
              avg: 8.9,
              comments: ['Giải toán hóa học nhanh và khoa học'],
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.5, 8.5, 9.0],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.6,
              comments: ['Nắm chắc lý thuyết hóa hữu cơ'],
            ),
            yearAvg: 8.7,
          ),
          SubjectMarkbook(
            subjectId: 26,
            subjectName: 'Sinh học',
            academicClassification: 'Giỏi',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 8.5, 9.0],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.6,
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [8.0, 8.5, 8.5],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.4,
            ),
            yearAvg: 8.5,
          ),
          SubjectMarkbook(
            subjectId: 27,
            subjectName: 'Lịch sử',
            academicClassification: 'Xuất sắc',
            semester1: SemesterMark(
              semester: 1,
              txScores: [8.5, 9.0, 8.5],
              gkScore: 8.5,
              ckScore: 8.5,
              avg: 8.6,
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.0, 9.0, 9.5],
              gkScore: 9.0,
              ckScore: 9.5,
              avg: 9.2,
            ),
            yearAvg: 9.0,
          ),
          SubjectMarkbook(
            subjectId: 28,
            subjectName: 'Tin học',
            academicClassification: 'Xuất sắc',
            semester1: SemesterMark(
              semester: 1,
              txScores: [9.5, 10.0, 9.5],
              gkScore: 9.5,
              ckScore: 10.0,
              avg: 9.7,
            ),
            semester2: SemesterMark(
              semester: 2,
              txScores: [9.0, 9.5, 9.5],
              gkScore: 9.5,
              ckScore: 9.5,
              avg: 9.4,
            ),
            yearAvg: 9.5,
          ),
          SubjectMarkbook(
            subjectId: 29,
            subjectName: 'Giáo dục thể chất',
            academicClassification: 'Đạt',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Tích cực tham gia các hoạt động thể thao trường'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: [
                'Thể lực tốt, hoàn thành đầy đủ các bài kiểm tra chạy và nhảy',
              ],
            ),
          ),
          SubjectMarkbook(
            subjectId: 30,
            subjectName: 'Giáo dục Quốc phòng và An ninh',
            academicClassification: 'Đạt',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Chấp hành nghiêm kỷ luật và tác phong quân sự'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: [
                'Nắm chắc điều lệnh đội ngũ và kỹ thuật bắn súng mô phỏng',
              ],
            ),
          ),
          SubjectMarkbook(
            subjectId: 31,
            subjectName: 'Hoạt động trải nghiệm, hướng nghiệp',
            academicClassification: 'Đạt',
            semester1: SemesterMark(
              semester: 1,
              comments: ['Gương mẫu, định hướng nghề nghiệp rõ ràng'],
            ),
            semester2: SemesterMark(
              semester: 2,
              comments: ['Tích cực tham gia dự án cộng đồng và hướng nghiệp'],
            ),
          ),
        ],
      );
    }
  }

  static List<Map<String, dynamic>> buildMockAttendance() {
    return [
      {'date': '17/10/2026', 'status': 'PRESENT', 'remarks': 'Đi học đúng giờ'},
      {'date': '16/10/2026', 'status': 'PRESENT', 'remarks': 'Đi học đúng giờ'},
      {'date': '15/10/2026', 'status': 'PRESENT', 'remarks': 'Đi học đúng giờ'},
      {'date': '14/10/2026', 'status': 'PRESENT', 'remarks': 'Đi học đúng giờ'},
      {'date': '13/10/2026', 'status': 'PRESENT', 'remarks': 'Đi học đúng giờ'},
    ];
  }

  static List<dynamic> buildAdaptiveHomework(EducationLevel eduLevel) {
    if (eduLevel == EducationLevel.primary) {
      return [
        {
          'assignmentId': 101,
          'title': 'Bài tập tuần 5: Đếm và so sánh các số trong phạm vi 10',
          'subjectName': 'Toán',
          'dueDate': '18/10/2026',
          'submissionStatus': 'IN_PROGRESS',
        },
        {
          'assignmentId': 102,
          'title': 'Luyện viết chữ đẹp nét cơ bản và chữ cái a, b, c',
          'subjectName': 'Tiếng Việt',
          'dueDate': '19/10/2026',
          'submissionStatus': 'IN_PROGRESS',
        },
        {
          'assignmentId': 103,
          'title':
              'Unit 1: Family - Tô màu và đọc tên các thành viên trong gia đình',
          'subjectName': 'Tiếng Anh',
          'dueDate': '12/10/2026',
          'submissionStatus': 'GRADED',
          'finalScore': 10.0,
        },
        {
          'assignmentId': 104,
          'title': 'Quan sát và nhận biết các bộ phận trên cơ thể người',
          'subjectName': 'Tự nhiên và Xã hội',
          'dueDate': '10/10/2026',
          'submissionStatus': 'GRADED',
          'finalScore': 9.5,
        },
      ];
    } else if (eduLevel == EducationLevel.secondary) {
      return [
        {
          'assignmentId': 201,
          'title': 'Tập hợp các số tự nhiên và phép tính lũy thừa cơ bản',
          'subjectName': 'Toán',
          'dueDate': '18/10/2026',
          'submissionStatus': 'IN_PROGRESS',
        },
        {
          'assignmentId': 202,
          'title':
              'Tóm tắt truyện dân gian Thạch Sanh và rút ra bài học ý nghĩa',
          'subjectName': 'Ngữ văn',
          'dueDate': '19/10/2026',
          'submissionStatus': 'IN_PROGRESS',
        },
        {
          'assignmentId': 203,
          'title': 'Unit 1: My New School - Vocabulary & Grammar Practice',
          'subjectName': 'Tiếng Anh',
          'dueDate': '12/10/2026',
          'submissionStatus': 'GRADED',
          'finalScore': 9.0,
        },
        {
          'assignmentId': 204,
          'title': 'Các phép đo cơ bản: Đo chiều dài, khối lượng và nhiệt độ',
          'subjectName': 'Khoa học tự nhiên',
          'dueDate': '10/10/2026',
          'submissionStatus': 'GRADED',
          'finalScore': 9.5,
        },
      ];
    } else {
      // THPT
      return [
        {
          'assignmentId': 28,
          'title': 'Bài tập tuần 5: Khảo sát sự biến thiên hàm số bậc hai',
          'subjectName': 'Toán học',
          'dueDate': '18/10/2026',
          'submissionStatus': 'IN_PROGRESS',
        },
        {
          'assignmentId': 2,
          'title': 'Đọc hiểu & Phân tích văn bản: Chiến thắng Mtao Mxây',
          'subjectName': 'Ngữ văn',
          'dueDate': '19/10/2026',
          'submissionStatus': 'IN_PROGRESS',
        },
        {
          'assignmentId': 3,
          'title': 'Bài luận ngắn: Ý thức giữ gìn bản sắc văn hóa dân tộc',
          'subjectName': 'Ngữ văn',
          'dueDate': '12/10/2026',
          'submissionStatus': 'GRADED',
          'finalScore': 9.5,
        },
        {
          'assignmentId': 4,
          'title': 'Trắc nghiệm: Động học chất điểm và chuyển động thẳng đều',
          'subjectName': 'Vật lý',
          'dueDate': '10/10/2026',
          'submissionStatus': 'GRADED',
          'finalScore': 10.0,
        },
      ];
    }
  }

  static List<dynamic> buildAdaptiveMaterials(EducationLevel eduLevel) {
    if (eduLevel == EducationLevel.primary) {
      return [
        {
          'id': 101,
          'fileId': 1,
          'title': 'Sách giáo khoa Toán 1 - Tập 1',
          'subjectName': 'Toán',
          'teacherName': 'Bộ GD&ĐT · Chân trời sáng tạo',
          'fileType': 'PDF',
          'fileSize': '24.5 MB',
          'pageCount': 118,
          'filePath':
              'file:///storage/emulated/0/Download/SGK_Toan_1_Tap_1.pdf',
          'createdAt': '2026-10-16',
          'isDownloaded': true,
        },
        {
          'id': 102,
          'title': 'Sách giáo khoa Tiếng Việt 1 - Tập 1',
          'subjectName': 'Tiếng Việt',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '28.2 MB',
          'pageCount': 140,
          'filePath':
              'file:///storage/emulated/0/Download/SGK_Tieng_Viet_1_Tap_1.pdf',
          'createdAt': '2026-10-14',
          'isDownloaded': true,
        },
        {
          'id': 103,
          'title': 'Sách Tiếng Anh 1 - Global Success',
          'subjectName': 'Tiếng Anh',
          'teacherName': 'Bộ GD&ĐT · Global Success',
          'fileType': 'PDF',
          'fileSize': '18.0 MB',
          'pageCount': 80,
          'filePath':
              'file:///storage/emulated/0/Download/Tieng_Anh_1_Global_Success.pdf',
          'createdAt': '2026-10-12',
          'isDownloaded': false,
        },
        {
          'id': 104,
          'title': 'Sách giáo khoa Tự nhiên và Xã hội 1',
          'subjectName': 'Tự nhiên và Xã hội',
          'teacherName': 'Bộ GD&ĐT · Cánh Diều',
          'fileType': 'PDF',
          'fileSize': '22.4 MB',
          'pageCount': 92,
          'filePath': 'file:///storage/emulated/0/Download/SGK_TNXH_1.pdf',
          'createdAt': '2026-10-10',
          'isDownloaded': false,
        },
        {
          'id': 105,
          'title': 'Sách giáo khoa Đạo đức 1',
          'subjectName': 'Đạo đức',
          'teacherName': 'Bộ GD&ĐT · Chân trời sáng tạo',
          'fileType': 'PDF',
          'fileSize': '15.6 MB',
          'pageCount': 64,
          'filePath': 'file:///storage/emulated/0/Download/SGK_Dao_duc_1.pdf',
          'createdAt': '2026-10-08',
          'isDownloaded': false,
        },
      ];
    } else if (eduLevel == EducationLevel.secondary) {
      return [
        {
          'id': 201,
          'fileId': 201,
          'title': 'Sách giáo khoa Toán 6 - Tập 1',
          'subjectName': 'Toán',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '35.0 MB',
          'pageCount': 120,
          'filePath':
              'file:///storage/emulated/0/Download/SGK_Toan_6_Tap_1.pdf',
          'createdAt': '2026-10-16',
          'isDownloaded': true,
        },
        {
          'id': 202,
          'title': 'Sách giáo khoa Ngữ văn 6 - Tập 1',
          'subjectName': 'Ngữ văn',
          'teacherName': 'Bộ GD&ĐT · Cánh Diều',
          'fileType': 'PDF',
          'fileSize': '42.0 MB',
          'pageCount': 136,
          'filePath':
              'file:///storage/emulated/0/Download/SGK_Ngu_van_6_Tap_1.pdf',
          'createdAt': '2026-10-14',
          'isDownloaded': true,
        },
        {
          'id': 203,
          'title': 'Sách Tiếng Anh 6 - Global Success',
          'subjectName': 'Tiếng Anh',
          'teacherName': 'Bộ GD&ĐT · Global Success',
          'fileType': 'PDF',
          'fileSize': '26.5 MB',
          'pageCount': 112,
          'filePath':
              'file:///storage/emulated/0/Download/Tieng_Anh_6_Global_Success.pdf',
          'createdAt': '2026-10-12',
          'isDownloaded': false,
        },
        {
          'id': 204,
          'title': 'Sách giáo khoa Khoa học tự nhiên 6',
          'subjectName': 'Khoa học tự nhiên',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '54.0 MB',
          'pageCount': 184,
          'filePath': 'file:///storage/emulated/0/Download/SGK_KHTN_6.pdf',
          'createdAt': '2026-10-10',
          'isDownloaded': false,
        },
        {
          'id': 205,
          'title': 'Sách giáo khoa Lịch sử và Địa lí 6',
          'subjectName': 'Lịch sử và Địa lí',
          'teacherName': 'Bộ GD&ĐT · Cánh Diều',
          'fileType': 'PDF',
          'fileSize': '38.0 MB',
          'pageCount': 156,
          'filePath': 'file:///storage/emulated/0/Download/SGK_LS_DL_6.pdf',
          'createdAt': '2026-10-09',
          'isDownloaded': false,
        },
        {
          'id': 206,
          'title': 'Sách giáo khoa Tin học 6',
          'subjectName': 'Tin học',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '21.0 MB',
          'pageCount': 96,
          'filePath': 'file:///storage/emulated/0/Download/SGK_Tin_hoc_6.pdf',
          'createdAt': '2026-10-08',
          'isDownloaded': false,
        },
        {
          'id': 207,
          'title': 'Sách giáo khoa Giáo dục công dân 6',
          'subjectName': 'Giáo dục công dân',
          'teacherName': 'Bộ GD&ĐT · Chân trời sáng tạo',
          'fileType': 'PDF',
          'fileSize': '18.5 MB',
          'pageCount': 72,
          'filePath': 'file:///storage/emulated/0/Download/SGK_GDCD_6.pdf',
          'createdAt': '2026-10-07',
          'isDownloaded': false,
        },
      ];
    } else {
      // THPT
      return [
        {
          'id': 101,
          'fileId': 1,
          'title': 'Sách giáo khoa Toán 10 - Tập 1',
          'subjectName': 'Toán',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '68.0 MB',
          'pageCount': 124,
          'filePath':
              'file:///storage/emulated/0/Download/SGK_Toan_10_Tap_1.pdf',
          'createdAt': '2026-10-16',
          'isDownloaded': true,
        },
        {
          'id': 1,
          'title': 'Sách giáo khoa Ngữ văn 10 - Tập 1',
          'subjectName': 'Ngữ văn',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '5.2 MB',
          'pageCount': 128,
          'filePath':
              'file:///storage/emulated/0/Download/SGK_Ngu_van_10_Tap_1.pdf',
          'createdAt': '2026-10-12',
          'isDownloaded': true,
        },
        {
          'id': 2,
          'title': 'Sách giáo khoa Vật lý 10',
          'subjectName': 'Vật lý',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '6.4 MB',
          'pageCount': 120,
          'filePath': 'file:///storage/emulated/0/Download/SGK_Vat_ly_10.pdf',
          'createdAt': '2026-10-11',
          'isDownloaded': false,
        },
        {
          'id': 3,
          'title': 'Sách Tiếng Anh 10 - Global Success',
          'subjectName': 'Tiếng Anh',
          'teacherName': 'Bộ GD&ĐT · Global Success',
          'fileType': 'PDF',
          'fileSize': '8.1 MB',
          'pageCount': 112,
          'filePath':
              'file:///storage/emulated/0/Download/Tieng_Anh_10_Global_Success.pdf',
          'createdAt': '2026-10-10',
          'isDownloaded': false,
        },
        {
          'id': 4,
          'title': 'Sách giáo khoa Hóa học 10',
          'subjectName': 'Hóa học',
          'teacherName': 'Bộ GD&ĐT · Kết nối tri thức',
          'fileType': 'PDF',
          'fileSize': '5.8 MB',
          'pageCount': 116,
          'filePath': 'file:///storage/emulated/0/Download/SGK_Hoa_hoc_10.pdf',
          'createdAt': '2026-10-09',
          'isDownloaded': false,
        },
      ];
    }
  }

  static List<Map<String, dynamic>> buildAdaptiveNotices(
    EducationLevel eduLevel,
  ) {
    if (eduLevel == EducationLevel.primary) {
      return [
        {
          'id': 1,
          'title': 'Họp phụ huynh đầu năm học 2026–2027 Khối 1',
          'date': '09/10/2026',
          'time': '17:00',
          'audience': 'Toàn trường',
          'sender': 'Ban Giám Hiệu',
          'isRead': false,
          'body':
              'Trường Tiểu học Đại Việt kính mời quý phụ huynh học sinh Lớp 1 tham dự buổi họp phụ huynh đầu năm học 2026-2027 tại phòng học của lớp. Kính mong quý phụ huynh có mặt đúng giờ.',
        },
        {
          'id': 2,
          'title': 'Đón học sinh tan học sớm chiều thứ Sáu',
          'date': '08/10/2026',
          'time': '15:30',
          'audience': 'Lớp 1A',
          'sender': 'Cô Nguyễn Thị Lan (GVCN)',
          'isRead': false,
          'body':
              'Kính báo quý phụ huynh lớp 1A: Chiều thứ Sáu ngày 16/10 giáo viên tham gia sinh hoạt chuyên môn, học sinh lớp 1A tan học lúc 16h00. Kính mong phụ huynh đón con đúng giờ.',
        },
        {
          'id': 3,
          'title': 'Kế hoạch kiểm tra sức khỏe và nha học đường định kỳ',
          'date': '05/10/2026',
          'time': '08:00',
          'audience': 'Khối 1',
          'sender': 'Phòng Y Tế Học Đường',
          'isRead': true,
          'body':
              'Học sinh toàn khối 1 sẽ được khám sức khỏe định kỳ (chiều cao, cân nặng, thị lực, răng miệng) từ ngày 19/10 đến 23/10. Phụ huynh vui lòng nhắc con ăn sáng đầy đủ.',
        },
        {
          'id': 4,
          'title': 'Hội thi Vở sạch chữ đẹp và Ngày hội Đọc sách',
          'date': '01/10/2026',
          'time': '07:30',
          'audience': 'Toàn trường',
          'sender': 'Tổng Phụ Trách Đội',
          'isRead': true,
          'body':
              'Liên đội trường Tiểu học Đại Việt phát động phong trào Giữ vở sạch - Viết chữ đẹp và Ngày hội đọc sách chào mừng năm học mới.',
        },
      ];
    } else if (eduLevel == EducationLevel.secondary) {
      return [
        {
          'id': 1,
          'title': 'Họp phụ huynh đầu năm học 2026–2027 Khối 6',
          'date': '09/10/2026',
          'time': '17:00',
          'audience': 'Toàn trường',
          'sender': 'Ban Giám Hiệu',
          'isRead': false,
          'body':
              'Trường THCS Đại Việt trân trọng kính mời quý phụ huynh học sinh Khối 6 tham dự buổi gặp mặt đầu năm và trao đổi định hướng chương trình GDPT 2018.',
        },
        {
          'id': 2,
          'title': 'Kế hoạch học tập tại phòng bộ môn Khoa học tự nhiên',
          'date': '08/10/2026',
          'time': '15:30',
          'audience': 'Lớp 6A',
          'sender': 'Thầy Nguyễn Văn Nam (GVCN)',
          'isRead': false,
          'body':
              'Kính báo các em học sinh lớp 6A: Tiết KHTN thứ 4 tuần tới sẽ học thực hành tại Phòng Lab KHTN tầng 2. Các em nhớ mang theo áo blouse bảo hộ.',
        },
        {
          'id': 3,
          'title': 'Đăng ký câu lạc bộ STEM và Thể thao học đường',
          'date': '05/10/2026',
          'time': '08:00',
          'audience': 'Khối 6',
          'sender': 'Đoàn Đội THCS',
          'isRead': true,
          'body':
              'Mở cổng đăng ký sinh hoạt CLB Robotics STEM, CLB Bóng rổ, Cờ vua năm học 2026-2027 cho học sinh khối 6.',
        },
        {
          'id': 4,
          'title': 'Phát động tuần lễ Học tập suốt đời',
          'date': '01/10/2026',
          'time': '07:30',
          'audience': 'Toàn trường',
          'sender': 'Ban Giám Hiệu',
          'isRead': true,
          'body':
              'Phát động phong trào tự học, nghiên cứu khoa học kỹ thuật và xây dựng văn hóa đọc trong toàn trường THCS.',
        },
      ];
    } else {
      // THPT
      return [
        {
          'id': 1,
          'title': 'Họp phụ huynh đầu học kỳ 1 năm học 2026–2027',
          'date': '09/10/2026',
          'time': '17:00',
          'audience': 'Toàn trường',
          'sender': 'Ban Giám Hiệu',
          'isRead': false,
          'body':
              'Nhà trường kính mời quý phụ huynh đến tham dự buổi họp phụ huynh đầu năm vào lúc 17:00 ngày 16/10/2026 tại Hội trường tầng 3. Nội dung: Phổ biến kế hoạch học tập, phương pháp rèn luyện và bầu Ban đại diện cha mẹ học sinh.',
        },
        {
          'id': 2,
          'title': 'Đổi giờ ra về chiều thứ Sáu ngày 16/10',
          'date': '08/10/2026',
          'time': '15:30',
          'audience': 'Lớp 10A1',
          'sender': 'Cô Lê Thu Hà (GVCN)',
          'isRead': false,
          'body':
              'Kính báo quý phụ huynh lớp 10A1: Chiều thứ Sáu ngày 16/10 nhà trường tổ chức tập huấn chuyên môn giáo viên, học sinh lớp 10A1 sẽ tan học sớm 30 phút (lúc 16h00). Kính mong quý phụ huynh đón con đúng giờ.',
        },
        {
          'id': 3,
          'title': 'Kế hoạch kiểm tra sức khỏe học sinh định kỳ',
          'date': '05/10/2026',
          'time': '08:00',
          'audience': 'Khối 10',
          'sender': 'Phòng Y Tế Học Đường',
          'isRead': true,
          'body':
              'Học sinh toàn khối 10 sẽ được khám sức khỏe định kỳ (chiều cao, cân nặng, thị lực) từ ngày 19/10 đến 23/10. Phụ huynh vui lòng nhắc con ăn sáng đầy đủ trước khi đến trường.',
        },
        {
          'id': 4,
          'title': 'Phát động phong trào thi đua chào mừng Ngày Nhà giáo 20/11',
          'date': '01/10/2026',
          'time': '07:30',
          'audience': 'Toàn trường',
          'sender': 'Đoàn Thanh Niên',
          'isRead': true,
          'body':
              'Đoàn trường THPT Đại Việt phát động chuỗi hoạt động ý nghĩa: Hội thi văn nghệ truyền thống, tuần học tốt hoa điểm 10 và giải bóng đá mini cấp trường.',
        },
      ];
    }
  }

  static List<Map<String, String>> buildLessonsForDay({
    required int dayIndex,
    required EducationLevel eduLevel,
  }) {
    if (eduLevel == EducationLevel.primary) {
      final primarySchedules = [
        // Thứ 2
        [
          {
            'time': '07:30–08:05',
            'subj': 'Tiếng Việt',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '08:15–08:50',
            'subj': 'Toán',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:10–09:45',
            'subj': 'Đạo đức',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:55–10:30',
            'subj': 'Hoạt động trải nghiệm',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
        ],
        // Thứ 3
        [
          {
            'time': '07:30–08:05',
            'subj': 'Toán',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '08:15–08:50',
            'subj': 'Tiếng Việt',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:10–09:45',
            'subj': 'Tiếng Anh',
            'teacher': 'Thầy James Brown',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:55–10:30',
            'subj': 'Mĩ thuật',
            'teacher': 'Cô Hoàng Mai',
            'room': 'Lớp 1A',
          },
        ],
        // Thứ 4
        [
          {
            'time': '07:30–08:05',
            'subj': 'Tiếng Việt',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '08:15–08:50',
            'subj': 'Toán',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:10–09:45',
            'subj': 'Tự nhiên và Xã hội',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:55–10:30',
            'subj': 'Âm nhạc',
            'teacher': 'Thầy Trần Hùng',
            'room': 'Lớp 1A',
          },
        ],
        // Thứ 5
        [
          {
            'time': '07:30–08:05',
            'subj': 'Toán',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '08:15–08:50',
            'subj': 'Tiếng Việt',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:10–09:45',
            'subj': 'Giáo dục thể chất',
            'teacher': 'Thầy Đỗ Long',
            'room': 'Sân trường',
          },
          {
            'time': '09:55–10:30',
            'subj': 'Tiếng Anh',
            'teacher': 'Thầy James Brown',
            'room': 'Lớp 1A',
          },
        ],
        // Thứ 6
        [
          {
            'time': '07:30–08:05',
            'subj': 'Tiếng Việt',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '08:15–08:50',
            'subj': 'Tự nhiên và Xã hội',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:10–09:45',
            'subj': 'Toán',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
          {
            'time': '09:55–10:30',
            'subj': 'Sinh hoạt lớp',
            'teacher': 'Cô Nguyễn Thị Lan',
            'room': 'Lớp 1A',
          },
        ],
      ];
      if (dayIndex >= 0 && dayIndex < primarySchedules.length) {
        return primarySchedules[dayIndex];
      }
      return [];
    } else if (eduLevel == EducationLevel.secondary) {
      final secondarySchedules = [
        // Thứ 2
        [
          {
            'time': '07:30–08:15',
            'subj': 'Toán',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.201',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Ngữ văn',
            'teacher': 'Cô Trần Lan',
            'room': 'P.201',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Tiếng Anh',
            'teacher': 'Cô Lê Thúy',
            'room': 'P.Lab 1',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Khoa học tự nhiên',
            'teacher': 'Thầy Phạm Minh',
            'room': 'P.KHTN',
          },
        ],
        // Thứ 3
        [
          {
            'time': '07:30–08:15',
            'subj': 'Ngữ văn',
            'teacher': 'Cô Trần Lan',
            'room': 'P.201',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Toán',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.201',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Lịch sử và Địa lí',
            'teacher': 'Thầy Hoàng Quân',
            'room': 'P.201',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Tin học',
            'teacher': 'Thầy Đỗ Long',
            'room': 'P.Tin 1',
          },
        ],
        // Thứ 4
        [
          {
            'time': '07:30–08:15',
            'subj': 'Khoa học tự nhiên',
            'teacher': 'Thầy Phạm Minh',
            'room': 'P.KHTN',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Tiếng Anh',
            'teacher': 'Cô Lê Thúy',
            'room': 'P.Lab 1',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Giáo dục công dân',
            'teacher': 'Cô Vũ Nga',
            'room': 'P.201',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Toán',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.201',
          },
        ],
        // Thứ 5
        [
          {
            'time': '07:30–08:15',
            'subj': 'Ngữ văn',
            'teacher': 'Cô Trần Lan',
            'room': 'P.201',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Lịch sử và Địa lí',
            'teacher': 'Thầy Hoàng Quân',
            'room': 'P.201',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Công nghệ',
            'teacher': 'Thầy Hoàng Quân',
            'room': 'P.201',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Giáo dục thể chất',
            'teacher': 'Thầy Lê Văn',
            'room': 'Sân thể thao',
          },
        ],
        // Thứ 6
        [
          {
            'time': '07:30–08:15',
            'subj': 'Tiếng Anh',
            'teacher': 'Cô Lê Thúy',
            'room': 'P.Lab 1',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Khoa học tự nhiên',
            'teacher': 'Thầy Phạm Minh',
            'room': 'P.KHTN',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Nghệ thuật',
            'teacher': 'Cô Hoàng Mai',
            'room': 'P.Nghệ thuật',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Sinh hoạt lớp',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.201',
          },
        ],
      ];
      if (dayIndex >= 0 && dayIndex < secondarySchedules.length) {
        return secondarySchedules[dayIndex];
      }
      return [];
    } else {
      // THPT
      final schedules = [
        // Thứ 2
        [
          {
            'time': '07:30–08:15',
            'subj': 'Toán',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.301',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Ngữ văn',
            'teacher': 'Cô Lê Thu Hà',
            'room': 'P.301',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Tiếng Anh',
            'teacher': 'Thầy Phạm Quốc Bảo',
            'room': 'P.Anh 1',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Vật lý',
            'teacher': 'Thầy Đặng Hoàng Long',
            'room': 'P.Lý',
          },
        ],
        // Thứ 3
        [
          {
            'time': '07:30–08:15',
            'subj': 'Ngữ văn',
            'teacher': 'Cô Lê Thu Hà',
            'room': 'P.301',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Toán',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.301',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Hóa học',
            'teacher': 'Cô Trần Mai',
            'room': 'P.Hóa',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Lịch sử',
            'teacher': 'Cô Vũ Lan',
            'room': 'P.301',
          },
        ],
        // Thứ 4
        [
          {
            'time': '07:30–08:15',
            'subj': 'Toán',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.301',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Tiếng Anh',
            'teacher': 'Thầy Phạm Quốc Bảo',
            'room': 'P.Anh 1',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Sinh học',
            'teacher': 'Cô Vũ Lan',
            'room': 'P.Sinh',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Tin học',
            'teacher': 'Thầy Đỗ Văn Long',
            'room': 'P.Tin 2',
          },
        ],
        // Thứ 5
        [
          {
            'time': '07:30–08:15',
            'subj': 'Ngữ văn',
            'teacher': 'Cô Lê Thu Hà',
            'room': 'P.301',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Vật lý',
            'teacher': 'Thầy Đặng Hoàng Long',
            'room': 'P.Lý',
          },
          {
            'time': '09:25–10:10',
            'subj': 'GDQP-AN',
            'teacher': 'Thầy Đỗ Văn Long',
            'room': 'Sân trường',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Địa lý',
            'teacher': 'Cô Trần Mai',
            'room': 'P.301',
          },
        ],
        // Thứ 6
        [
          {
            'time': '07:30–08:15',
            'subj': 'Tiếng Anh',
            'teacher': 'Thầy Phạm Quốc Bảo',
            'room': 'P.Anh 1',
          },
          {
            'time': '08:20–09:05',
            'subj': 'Hóa học',
            'teacher': 'Cô Trần Mai',
            'room': 'P.Hóa',
          },
          {
            'time': '09:25–10:10',
            'subj': 'Toán',
            'teacher': 'Thầy Nguyễn Văn Nam',
            'room': 'P.301',
          },
          {
            'time': '10:15–11:00',
            'subj': 'Sinh hoạt lớp',
            'teacher': 'Cô Lê Thu Hà',
            'room': 'P.301',
          },
        ],
      ];

      if (dayIndex >= 0 && dayIndex < schedules.length) {
        return schedules[dayIndex];
      }
      return [];
    }
  }
}
