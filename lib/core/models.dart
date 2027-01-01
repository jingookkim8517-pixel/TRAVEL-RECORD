/// 갤러리 사진 한 장에 대한 참조. 사진 파일은 복사하지 않고 ID만 가진다.
class PhotoRef {
  const PhotoRef({
    required this.assetId,
    required this.takenAtUtc,
    this.lat,
    this.lng,
  });

  final String assetId;
  final DateTime takenAtUtc;
  final double? lat;
  final double? lng;

  bool get hasLocation => lat != null && lng != null;
}

/// 사용자가 확정한 장소. 직접 입력한 장소는 좌표가 없을 수 있다.
class Place {
  const Place({
    required this.name,
    this.address,
    this.category,
    this.lat,
    this.lng,
    this.kakaoId,
  });

  final String name;
  final String? address;
  final String? category;
  final double? lat;
  final double? lng;
  final String? kakaoId;
}

/// 아직 확정하지 않은 방문 후보. lat/lng가 null이면 장소 미정.
class VisitDraft {
  const VisitDraft({
    required this.photos,
    required this.startUtc,
    required this.endUtc,
    this.lat,
    this.lng,
  });

  final List<PhotoRef> photos;
  final DateTime startUtc;
  final DateTime endUtc;
  final double? lat;
  final double? lng;

  bool get hasLocation => lat != null && lng != null;
}

class MenuLine {
  const MenuLine(this.name, {this.priceWon});

  final String name;
  final int? priceWon;
}

enum Channel { instagram, facebook, naverBlog, x }

/// 화면에 보이는 SNS 이름.
String channelLabel(Channel c) {
  switch (c) {
    case Channel.instagram:
      return '인스타그램';
    case Channel.facebook:
      return '페이스북';
    case Channel.naverBlog:
      return '블로그';
    case Channel.x:
      return 'X';
  }
}

enum PostStatus { notPosted, scheduled, posted, failed }

/// 확정되어 저장된 방문 기록.
class Visit {
  const Visit({
    required this.id,
    required this.place,
    required this.startUtc,
    required this.endUtc,
    this.assetIds = const [],
    this.menus = const [],
    this.rating,
    this.memo = '',
    this.tripId,
    this.posts = const {},
  });

  final int id;
  final Place place;
  final DateTime startUtc;
  final DateTime endUtc;
  final List<String> assetIds;
  final List<MenuLine> menus;
  final int? rating;
  final String memo;
  final int? tripId;
  final Map<Channel, PostStatus> posts;

  PostStatus statusOf(Channel channel) =>
      posts[channel] ?? PostStatus.notPosted;

  Visit copyWith({
    Place? place,
    List<String>? assetIds,
    List<MenuLine>? menus,
    int? rating,
    String? memo,
    int? tripId,
    Map<Channel, PostStatus>? posts,
  }) {
    return Visit(
      id: id,
      place: place ?? this.place,
      startUtc: startUtc,
      endUtc: endUtc,
      assetIds: assetIds ?? this.assetIds,
      menus: menus ?? this.menus,
      rating: rating ?? this.rating,
      memo: memo ?? this.memo,
      tripId: tripId ?? this.tripId,
      posts: posts ?? this.posts,
    );
  }
}

class Trip {
  const Trip({
    required this.id,
    required this.name,
    required this.startUtc,
    required this.endUtc,
  });

  final int id;
  final String name;
  final DateTime startUtc;
  final DateTime endUtc;
}
