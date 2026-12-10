class Teacher {
  final String id;
  final String name;
  final String subject;
  final String email;
  final String phone;
  final String qualification;
  final String experience;
  final String photoUrl;
  bool isPresent;
  final int? userId;
  final String? username;
  final bool isLocked;

  Teacher({
    required this.id,
    required this.name,
    required this.subject,
    this.email = '',
    this.phone = '',
    this.qualification = '',
    this.experience = '',
    this.photoUrl = 'assets/teacher_placeholder.png',
    this.isPresent = true,
    this.userId,
    this.username,
    this.isLocked = false,
  });

  factory Teacher.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'];
    int? parsedUserId;
    String? parsedUsername;
    bool parsedIsLocked = false;
    if (userObj is Map) {
      parsedUserId = int.tryParse(userObj['id']?.toString() ?? '');
      parsedUsername = userObj['username']?.toString();
      parsedIsLocked = userObj['lockTime'] != null;
    }

    return Teacher(
      id: json['id'].toString(),
      name: json['name'] ?? '',
      subject: json['subjectSpecialization'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      qualification: json['qualification'] ?? '',
      experience: '',
      photoUrl: json['photoUrl'] ?? 'assets/teacher_placeholder.png',
      userId: parsedUserId ?? int.tryParse(json['userId']?.toString() ?? ''),
      username: parsedUsername ?? json['username']?.toString(),
      isLocked: parsedIsLocked || (json['isLocked'] == true),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'subjectSpecialization': subject,
      'email': email,
      'phone': phone,
      'qualification': qualification,
      'photoUrl': photoUrl,
    };
  }
}
