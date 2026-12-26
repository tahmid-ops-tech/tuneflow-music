class ChannelModel {
  final String id;
  final String title;
  final String description;
  final String thumbnailUrl;

  const ChannelModel({
    required this.id,
    required this.title,
    this.description = '',
    this.thumbnailUrl = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'thumbnailUrl': thumbnailUrl,
      };

  factory ChannelModel.fromMap(Map<String, dynamic> map) => ChannelModel(
        id: map['id']?.toString() ?? '',
        title: map['title']?.toString() ?? 'Unknown Channel',
        description: map['description']?.toString() ?? '',
        thumbnailUrl: map['thumbnailUrl']?.toString() ?? '',
      );
}
