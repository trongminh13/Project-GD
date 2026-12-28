class Student {
  final String id;
  final String name;
  final String className;
  final String fatherName;
  final String motherName;
  final String cccd;
  final String gender;
  final String photoUrl;

  final String admissionNumber;
  final String mobileNumber;
  final String address;
  final int? userId;
  final String? username;
  final bool isLocked;

  Student({
    required this.id,
    required this.name,
    required this.className,
    required this.fatherName,
    required this.motherName,
    required this.cccd,
    required this.gender,
    required this.photoUrl,
    this.admissionNumber = '',
    this.mobileNumber = '0',
    this.address = '',
    this.userId,
    this.username,
    this.isLocked = false,
  });

  factory Student.fromJson(Map<String, dynamic> json) {
    // Backend returns nested schoolClass object: {id: 1, grade: "5", section: "A"}
    final schoolClass = json['schoolClass'];
    String className = '';
    if (schoolClass != null && schoolClass is Map) {
      final grade = schoolClass['grade']?.toString().trim() ?? '';
      final section = schoolClass['section']?.toString().trim() ?? '';
      className = section.isNotEmpty && grade.isNotEmpty
          ? '$grade-$section'
          : grade;
    } else {
      className = json['className']?.toString() ?? '';
    }

    // Backend returns nested parent object: {name: "...", phone: "..."}
    final parent = json['parent'];
    String fatherName = '';
    String mobileNumber = '';
    if (parent != null && parent is Map) {
      fatherName = parent['name']?.toString() ?? '';
      mobileNumber = parent['phone']?.toString() ?? '';
    } else {
      fatherName = json['fatherName']?.toString() ?? '';
      mobileNumber = json['mobileNumber']?.toString() ?? '';
    }

    final userObj = json['user'];
    int? parsedUserId;
    String? parsedUsername;
    bool parsedIsLocked = false;
    if (userObj is Map) {
      parsedUserId = int.tryParse(userObj['id']?.toString() ?? '');
      parsedUsername = userObj['username']?.toString();
      parsedIsLocked = userObj['lockTime'] != null;
    }

    return Student(
      id: json['id'].toString(),
      name: json['name'] ?? '',
      className: className,
      fatherName: fatherName,
      motherName: json['motherName'] ?? '',
      cccd: json['cccd'] ?? json['cccdMasked'] ?? '',
      gender: json['gender'] ?? 'Male',
      photoUrl: json['photoUrl'] ?? 'assets/student_boy.png',
      admissionNumber: json['admissionNumber'] ?? '',
      mobileNumber: mobileNumber,
      address: json['address'] ?? '',
      userId: parsedUserId ?? int.tryParse(json['userId']?.toString() ?? ''),
      username: parsedUsername ?? json['username']?.toString(),
      isLocked: parsedIsLocked || (json['isLocked'] == true),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'className': className,
      'fatherName': fatherName,
      'motherName': motherName,
      'cccd': cccd,
      'gender': gender,
      'photoUrl': photoUrl,
      'admissionNumber': admissionNumber,
      'mobileNumber': mobileNumber,
      'address': address,
    };
  }
}
