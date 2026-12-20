class AppAd {
  const AppAd({required this.id, required this.title, required this.placement, required this.destinationToken, this.body, this.imageUrl, this.buttonText});
  final int id;
  final String title;
  final String placement;
  final String destinationToken;
  final String? body;
  final String? imageUrl;
  final String? buttonText;

  factory AppAd.fromJson(Map<String, dynamic> json) {
    final id = json['id']; final title = json['title']; final placement = json['placement']; final token = json['destination_token'];
    if (id is! int || title is! String || title.trim().isEmpty || placement is! String || token is! String) throw const FormatException('Invalid ad response');
    final rawImage = json['image_url']; final image = rawImage is String ? Uri.tryParse(rawImage) : null;
    return AppAd(id: id,title:title,placement:placement,destinationToken:token,body:json['body'] is String?json['body']:null,imageUrl:image?.scheme=='https'||image?.scheme=='http'?rawImage:null,buttonText:json['button_text'] is String?json['button_text']:null);
  }
}
