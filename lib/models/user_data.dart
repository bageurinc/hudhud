class UserData {
  int id;
  String nama, email, photo;
  String? phone;
  UserData({
    required this.id,
    required this.nama,
    required this.email,
    this.photo = "https://hud2.bageur-inc.workers.dev/media/assets/app_icon.png",
    this.phone,
  });
}
