import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:travel_record/features/places/place_service.dart';

http.Response json(Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), 200);

Map<String, String> doc(String id, String name, String distance) => {
      'id': id,
      'place_name': name,
      'category_group_name': '음식점',
      'category_name': '음식점 > 한식',
      'road_address_name': '전남 완도군 완도읍 1',
      'x': '126.75',
      'y': '34.31',
      'distance': distance,
    };

void main() {
  test('세 카테고리 결과를 합쳐 가까운 순 3개', () async {
    final requests = <Uri>[];
    final client = MockClient((req) async {
      requests.add(req.url);
      expect(req.headers['Authorization'], 'KakaoAK key');
      switch (req.url.queryParameters['category_group_code']) {
        case 'FD6':
          return json({
            'documents': [doc('1', '먼 식당', '80'), doc('2', '가까운 식당', '10')],
          });
        case 'CE7':
          return json({
            'documents': [doc('3', '카페', '40'), doc('2', '가까운 식당', '10')],
          });
        default:
          return json({
            'documents': [doc('4', '전망대', '60')],
          });
      }
    });
    final places = await KakaoPlaceService(client, 'key').nearby(34.31, 126.75);
    expect(places.map((p) => p.name), ['가까운 식당', '카페', '전망대']);
    expect(places.first.address, '전남 완도군 완도읍 1');
    expect(places.first.lat, 34.31);
    expect(requests.length, 3);
    expect(requests.first.queryParameters['radius'], '100');
  });

  test('서버 오류면 빈 목록', () async {
    final client = MockClient((_) async => http.Response('oops', 500));
    expect(await KakaoPlaceService(client, 'key').nearby(37.5, 127.0), isEmpty);
  });

  test('연결 실패면 빈 목록', () async {
    final client = MockClient((_) async => throw Exception('offline'));
    expect(await KakaoPlaceService(client, 'key').nearby(37.5, 127.0), isEmpty);
  });

  test('응답 형식이 달라도 빈 목록', () async {
    final client = MockClient((_) async => http.Response('not json', 200));
    expect(await KakaoPlaceService(client, 'key').nearby(37.5, 127.0), isEmpty);
  });

  test('키가 비어 있으면 요청하지 않고 빈 목록', () async {
    var count = 0;
    final client = MockClient((_) async {
      count++;
      return json({'documents': []});
    });
    final service = KakaoPlaceService(client, '');
    expect(await service.nearby(37.5, 127.0), isEmpty);
    expect(await service.search('전복'), isEmpty);
    expect(count, 0);
  });

  test('이름 검색은 좌표를 함께 보낸다', () async {
    late Uri seen;
    final client = MockClient((req) async {
      seen = req.url;
      return json({
        'documents': [doc('1', '완도 전복거리', '')],
      });
    });
    final places = await KakaoPlaceService(client, 'key')
        .search(' 전복 ', lat: 34.31, lng: 126.75);
    expect(places.single.name, '완도 전복거리');
    expect(seen.path, '/v2/local/search/keyword.json');
    expect(seen.queryParameters['query'], '전복');
    expect(seen.queryParameters['x'], '126.75');
  });
}
