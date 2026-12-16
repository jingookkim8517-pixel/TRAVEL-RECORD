# 여행·핫플 기록 앱 1단계(기록 + 공유 넘기기) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 갤러리 사진으로 방문 기록을 자동으로 만들고, 문구 초안과 함께 인스타그램·페이스북 앱으로 넘겨 게시할 수 있는 안드로이드 앱을 만든다.

**Architecture:** 플러터 단일 앱. 사진 묶기·여행 인식·문구 생성은 화면과 분리된 순수 Dart 함수로 두어 단위 테스트로 검증한다. 기록은 기기 안 SQLite에 저장하고 사진은 갤러리 ID만 참조한다. 서버는 없다.

**Tech Stack:** Flutter(Dart), drift(SQLite), photo_manager(갤러리), flutter_map + OpenStreetMap(지도), 카카오 로컬 API(장소 검색, http), share_plus(공유), flutter_local_notifications + workmanager(저녁 알림), flutter_riverpod(상태).

**Spec:** https://claude.ai/artifact/KCLncTaQGqe1iqUj8cuNNK (여행·핫플 기록 앱 설계서)

## Global Constraints

- 안드로이드 먼저. minSdk 26, targetSdk는 설치된 Flutter 안정판 기본값.
- 사진 파일을 앱 저장소로 복사하지 않는다. `assetId`만 저장한다.
- 사용자가 버튼을 누르기 전에는 어떤 것도 SNS로 나가지 않는다.
- 추정한 장소는 사용자가 확정하기 전까지 DB에 저장하지 않는다.
- 방문 묶기 기준: 사진 간격 2시간 이내, 반경 100m 이내.
- 위치 없는 사진: 앞뒤 10분 이내에 위치 있는 사진이 있으면 그 방문에 넣고, 없으면 `장소 미정`.
- 문구에 가격과 별점은 기본으로 넣지 않는다.
- 카카오 REST 키는 코드에 넣지 않고 `--dart-define=KAKAO_REST_KEY=...`로 주입한다.
- 화면 문구는 모두 한국어.
- 1단계에 넣지 않는 것: 메타 로그인·직접 게시·예약·반응 집계·글자 인식(OCR)·과거 사진 일괄 정리.

## Review Focus

1. 위치 권한(ACCESS_MEDIA_LOCATION) 거부 → 앱이 멈추지 않고 모든 사진을 `장소 미정` 방문으로 보여준다. (Task 4)
2. 자정을 넘긴 방문(23:30~00:40) → 하나의 방문으로 묶이고 시작 날짜에 표시된다. (Task 2)
3. 갤러리에서 지워진 사진 → 기록은 남고 해당 사진만 빠지며, 사진이 0장이 되어도 기록은 열린다. (Task 6)
4. 인터넷 없음·카카오 응답 실패 → 후보 목록 대신 "장소를 직접 입력" 칸이 나온다. (Task 5)
5. 해외에서 찍은 사진 → 촬영지 현지 시각이 아니라 기기 시각 기준이어도 묶기 순서가 뒤집히지 않는다(UTC로 비교). (Task 2)

## File Structure

```
lib/
  main.dart                      앱 시작, 라우팅, 하단 탭(오늘·지도·타임라인·설정)
  core/
    models.dart                  PhotoRef, VisitDraft, Visit, Place, Trip, PostStatus, Channel
    geo.dart                     distanceMeters()
  features/
    clustering/visit_clusterer.dart   clusterVisits()
    clustering/trip_detector.dart     detectTrips()
    gallery/gallery_scanner.dart      GalleryScanner
    places/place_service.dart         PlaceService, KakaoPlaceService
    records/database.dart             drift 테이블과 AppDatabase
    records/visit_repository.dart     VisitRepository
    caption/caption_builder.dart      buildCaption()
    share/share_service.dart          ShareService
    notify/evening_reminder.dart      EveningReminder
    backup/backup_service.dart        BackupService
  screens/
    today_screen.dart, map_screen.dart, timeline_screen.dart,
    visit_detail_screen.dart, settings_screen.dart
test/  (lib 구조와 같은 경로에 *_test.dart)
```

---

### Task 1: 프로젝트 뼈대와 모델

**Files:**
- Create: `pubspec.yaml`, `lib/main.dart`, `lib/core/models.dart`, `lib/core/geo.dart`
- Test: `test/core/geo_test.dart`

**Interfaces:**
- Produces:
  - `class PhotoRef { String assetId; DateTime takenAtUtc; double? lat; double? lng; }`
  - `class Place { String name; String? address; String? category; double? lat; double? lng; String? kakaoId; }`
  - `class VisitDraft { List<PhotoRef> photos; DateTime startUtc; DateTime endUtc; double? lat; double? lng; }` (`lat/lng == null`이면 장소 미정)
  - `class Visit { int id; Place place; DateTime startUtc; DateTime endUtc; List<String> assetIds; List<MenuLine> menus; int? rating; String memo; int? tripId; Map<Channel, PostStatus> posts; }`
  - `class Trip { int id; String name; DateTime startUtc; DateTime endUtc; }`
  - `enum Channel { instagram, facebook }`
  - `enum PostStatus { notPosted, scheduled, posted, failed }`
  - `double distanceMeters(double lat1, double lng1, double lat2, double lng2)` (하버사인)

- [ ] **Step 1:** `flutter create --org com.meolgook --platforms android travel_record` 후 Tech Stack의 패키지를 `pubspec.yaml`에 추가
- [ ] **Step 2: 실패하는 테스트 작성**

```dart
test('서울시청-광화문 거리는 약 600m', () {
  final d = distanceMeters(37.5663, 126.9779, 37.5716, 126.9769);
  expect(d, closeTo(596, 30));
});
test('같은 좌표는 0m', () => expect(distanceMeters(35, 127, 35, 127), 0));
```

- [ ] **Step 3:** `flutter test test/core/geo_test.dart` → FAIL 확인
- [ ] **Step 4:** `models.dart`, `geo.dart` 구현
- [ ] **Step 5:** 테스트 PASS 확인 후 커밋 `"프로젝트 뼈대와 모델"`

### Task 2: 방문 묶기

**Files:**
- Create: `lib/features/clustering/visit_clusterer.dart`
- Test: `test/features/clustering/visit_clusterer_test.dart`

**Interfaces:**
- Consumes: `PhotoRef`, `VisitDraft`, `distanceMeters`
- Produces: `List<VisitDraft> clusterVisits(List<PhotoRef> photos, {Duration maxGap = const Duration(hours: 2), double radiusMeters = 100, Duration orphanWindow = const Duration(minutes: 10)})` — 결과는 `startUtc` 오름차순. 방문의 `lat/lng`는 위치 있는 사진들의 평균.

- [ ] **Step 1: 실패하는 테스트 작성** (헬퍼 `p(id, 'HH:mm', lat, lng)` 사용, 날짜는 2026-12-16 UTC)

```dart
test('같은 장소·2시간 이내 사진은 한 방문', () {
  final v = clusterVisits([p('a','12:00',37.5,127.0), p('b','13:30',37.5001,127.0)]);
  expect(v.length, 1); expect(v.first.photos.length, 2);
});
test('100m 넘게 떨어지면 다른 방문', () {
  final v = clusterVisits([p('a','12:00',37.5,127.0), p('b','12:10',37.51,127.0)]);
  expect(v.length, 2);
});
test('같은 장소라도 2시간 넘게 비면 다른 방문', () {
  final v = clusterVisits([p('a','12:00',37.5,127.0), p('b','14:01',37.5,127.0)]);
  expect(v.length, 2);
});
test('위치 없는 사진은 10분 이내 방문에 붙는다', () {
  final v = clusterVisits([p('a','12:00',37.5,127.0), p('b','12:08',null,null)]);
  expect(v.length, 1); expect(v.first.photos.length, 2);
});
test('붙을 곳 없는 위치 없는 사진은 장소 미정 방문', () {
  final v = clusterVisits([p('a','12:00',37.5,127.0), p('b','15:00',null,null)]);
  expect(v.length, 2); expect(v.last.lat, isNull);
});
test('자정을 넘겨도 한 방문', () {
  final v = clusterVisits([pAt('a', DateTime.utc(2026,12,16,14,30), 37.5,127.0),   // KST 23:30
                           pAt('b', DateTime.utc(2026,12,16,15,40), 37.5,127.0)]); // KST 00:40
  expect(v.length, 1);
});
test('입력 순서가 섞여도 시간순으로 묶는다', () {
  final v = clusterVisits([p('b','13:00',37.5,127.0), p('a','12:00',37.5,127.0)]);
  expect(v.single.photos.first.assetId, 'a');
});
test('빈 목록은 빈 결과', () => expect(clusterVisits([]), isEmpty));
```

- [ ] **Step 2:** FAIL 확인
- [ ] **Step 3:** 구현. 위치 있는 사진을 UTC 시간순으로 훑으며 현재 방문의 중심과 100m 이내이고 직전 사진과 2시간 이내면 합치고, 아니면 새 방문. 그다음 위치 없는 사진을 가장 가까운 시각의 방문(10분 이내)에 붙이고, 남은 것은 서로 10분 이내끼리 묶어 장소 미정 방문으로 만든다.
- [ ] **Step 4:** PASS 확인 후 커밋 `"방문 묶기"`

### Task 3: 여행 인식

**Files:**
- Create: `lib/features/clustering/trip_detector.dart`
- Test: `test/features/clustering/trip_detector_test.dart`

**Interfaces:**
- Produces:
  - `class TripCandidate { DateTime startUtc; DateTime endUtc; List<int> visitIndexes; }`
  - `List<TripCandidate> detectTrips(List<VisitDraft> visits, {required double homeLat, required double homeLng, double awayKm = 50, int minDays = 2})` — 생활권에서 50km 넘게 떨어진 방문이 달력 기준(KST) 연속 2일 이상 이어지면 여행 하나. 장소 미정 방문은 판단에서 제외하되 여행 기간 안에 있으면 포함.

- [ ] **Step 1: 실패하는 테스트 작성**

```dart
// home = 서울(37.55,126.97), 제주 = (33.50,126.53)
test('제주에서 이틀 연속 방문이면 여행 1건', () { expect(detectTrips(jeju2days, homeLat:37.55, homeLng:126.97).length, 1); });
test('당일치기는 여행이 아니다', () { expect(detectTrips(jeju1day, homeLat:37.55, homeLng:126.97), isEmpty); });
test('생활권 방문만 있으면 여행 없음', () { expect(detectTrips(seoulOnly, homeLat:37.55, homeLng:126.97), isEmpty); });
test('사이에 집에 다녀오면 여행 2건', () { expect(detectTrips(jeju_home_busan, homeLat:37.55, homeLng:126.97).length, 2); });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인 후 커밋 `"여행 인식"`

### Task 4: 갤러리 읽기

**Files:**
- Create: `lib/features/gallery/gallery_scanner.dart`
- Modify: `android/app/src/main/AndroidManifest.xml` (READ_MEDIA_IMAGES, READ_EXTERNAL_STORAGE maxSdk 32, ACCESS_MEDIA_LOCATION, POST_NOTIFICATIONS, INTERNET)
- Test: `test/features/gallery/gallery_scanner_test.dart`

**Interfaces:**
- Produces:
  - `enum GalleryAccess { granted, photosOnly, denied }` (`photosOnly` = 사진은 읽지만 위치는 못 읽음)
  - `abstract class GallerySource { Future<GalleryAccess> requestAccess(); Future<List<PhotoRef>> photosBetween(DateTime fromUtc, DateTime toUtc); Future<bool> exists(String assetId); }`
  - `class PhotoManagerGallerySource implements GallerySource` (photo_manager 사용, 좌표 0,0은 `null`로 변환)
  - `class GalleryScanner { GalleryScanner(GallerySource source); Future<List<VisitDraft>> draftsForDay(DateTime dayKst); }` — 해당 날짜 00:00~다음 날 04:00(KST) 사진을 읽어 `clusterVisits`에 넘긴다.

- [ ] **Step 1: 실패하는 테스트 작성** (가짜 `GallerySource` 사용)

```dart
test('위치 권한이 없으면 모든 방문이 장소 미정', () async {
  final s = GalleryScanner(FakeSource(access: GalleryAccess.photosOnly, photos: [noLoc('a','12:00'), noLoc('b','12:05')]));
  final d = await s.draftsForDay(DateTime(2026,12,16));
  expect(d.single.lat, isNull);
});
test('권한 거부면 빈 목록을 돌려주고 예외가 없다', () async {
  final s = GalleryScanner(FakeSource(access: GalleryAccess.denied, photos: []));
  expect(await s.draftsForDay(DateTime(2026,12,16)), isEmpty);
});
test('새벽 4시 이전 사진은 전날로 포함', () async { /* 12/17 01:00 KST 사진이 12/16 조회에 포함 */ });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인 후 커밋 `"갤러리 읽기"`

### Task 5: 장소 후보 찾기

**Files:**
- Create: `lib/features/places/place_service.dart`
- Test: `test/features/places/place_service_test.dart`

**Interfaces:**
- Produces:
  - `abstract class PlaceService { Future<List<Place>> nearby(double lat, double lng); Future<List<Place>> search(String keyword, {double? lat, double? lng}); }`
  - `class KakaoPlaceService implements PlaceService { KakaoPlaceService(http.Client client, String restKey); }` — `nearby`는 카카오 로컬 카테고리 검색(`FD6` 음식점, `CE7` 카페, `AT4` 관광명소)을 반경 100m로 호출해 거리순 상위 3개를 돌려준다. 실패·시간 초과(5초)·키 없음이면 예외 대신 빈 목록.

- [ ] **Step 1: 실패하는 테스트 작성** (`MockClient` 사용)

```dart
test('세 카테고리 결과를 합쳐 가까운 순 3개', () async { expect((await svc.nearby(37.5,127.0)).length, 3); /* 첫 항목이 가장 가까움 */ });
test('서버 오류면 빈 목록', () async { expect(await failing.nearby(37.5,127.0), isEmpty); });
test('키가 비어 있으면 요청하지 않고 빈 목록', () async { expect(await noKey.nearby(37.5,127.0), isEmpty); expect(requestCount, 0); });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인 후 커밋 `"장소 후보 찾기"`

### Task 6: 기록 저장과 오늘 화면

**Files:**
- Create: `lib/features/records/database.dart`, `lib/features/records/visit_repository.dart`, `lib/screens/today_screen.dart`, `lib/screens/visit_detail_screen.dart`
- Test: `test/features/records/visit_repository_test.dart`, `test/screens/today_screen_test.dart`

**Interfaces:**
- Consumes: `VisitDraft`, `Place`, `Visit`, `GalleryScanner`, `PlaceService`, `GallerySource.exists`
- Produces:
  - `class VisitRepository { Future<int> confirm(VisitDraft draft, Place place, {List<MenuLine> menus = const [], int? rating, String memo = ''}); Future<void> update(Visit v); Future<void> delete(int id); Future<List<Visit>> all(); Future<List<Visit>> onDay(DateTime dayKst); Future<Visit?> byId(int id); Future<void> setPostStatus(int id, Channel c, PostStatus s); Future<Set<String>> usedAssetIds(); Future<void> dismissDraft(List<String> assetIds); Future<Set<String>> dismissedAssetIds(); }`
  - 오늘 화면: 이미 기록되었거나 버린 사진이 들어 있는 후보는 보이지 않는다. 후보 카드에서 장소 후보 3개 + "직접 입력"을 보여주고, 고르면 별점·메모·메뉴 입력 후 저장.

- [ ] **Step 1: 실패하는 테스트 작성** (drift 메모리 DB)

```dart
test('확정하면 저장되고 사진 ID가 남는다', () async { final id = await repo.confirm(draft, place); expect((await repo.byId(id))!.assetIds, ['a','b']); });
test('새 기록의 게시 상태는 두 채널 모두 notPosted', () async { /* posts[instagram]==notPosted, posts[facebook]==notPosted */ });
test('확정 전에는 아무것도 저장되지 않는다', () async { expect(await repo.all(), isEmpty); });
test('버린 후보의 사진은 dismissed에 남는다', () async { await repo.dismissDraft(['x']); expect(await repo.dismissedAssetIds(), {'x'}); });
testWidgets('장소 후보가 없으면 직접 입력 칸이 나온다', (t) async { /* PlaceService가 [] 반환 → find.text('장소를 직접 입력') */ });
testWidgets('지워진 사진만 있는 기록도 상세 화면이 열린다', (t) async { /* exists()==false → find.text('사진이 갤러리에서 삭제되었습니다') */ });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인 후 커밋 `"기록 저장과 오늘 화면"`

### Task 7: 지도와 타임라인

**Files:**
- Create: `lib/screens/map_screen.dart`, `lib/screens/timeline_screen.dart`
- Modify: `lib/main.dart` (하단 탭 연결), `lib/features/records/visit_repository.dart` (여행 저장)
- Test: `test/screens/timeline_screen_test.dart`

**Interfaces:**
- Consumes: `VisitRepository.all()`, `detectTrips`
- Produces: `Future<void> VisitRepository.saveTrips(List<TripCandidate> c, List<Visit> visits)` (기본 이름은 `"M월 D일 여행"`, 타임라인에서 이름 변경 가능), `Future<List<Trip>> VisitRepository.trips()`. 지도는 flutter_map + OSM 타일, 핀을 누르면 `VisitDetailScreen`. 타임라인은 최신순, 장소 이름·메뉴·메모 검색.

- [ ] **Step 1: 실패하는 테스트 작성**

```dart
testWidgets('타임라인은 최신 방문이 위', (t) async { /* 12/16 기록이 12/10 기록보다 먼저 */ });
testWidgets('검색어가 메뉴에 있으면 걸린다', (t) async { /* '전복죽' 입력 → 1건 */ });
testWidgets('기록이 없으면 안내 문구', (t) async { /* find.text('아직 기록이 없습니다') */ });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인 후 커밋 `"지도와 타임라인"`

### Task 8: 문구 초안

**Files:**
- Create: `lib/features/caption/caption_builder.dart`
- Test: `test/features/caption/caption_builder_test.dart`

**Interfaces:**
- Produces: `String buildCaption(Visit v, {bool includeRating = false, bool includePrice = false, List<String> extraTags = const []})` — 1줄: `장소이름 — 메모`(메모가 없으면 장소 이름만). 2줄: 메뉴를 `, `로 연결(없으면 줄 생략). 마지막 줄: 해시태그 = 주소의 시·구 이름, 카테고리, 장소 이름(공백 제거), `extraTags`. 중복 태그 제거, 최대 15개.

- [ ] **Step 1: 실패하는 테스트 작성**

```dart
test('기본 문구', () {
  expect(buildCaption(visit(name:'완도 전복거리', memo:'국물이 진하다', menus:['전복죽','물회'], address:'전남 완도군 완도읍', category:'음식점')),
    '완도 전복거리 — 국물이 진하다\n전복죽, 물회\n#완도군 #음식점 #완도전복거리');
});
test('메모와 메뉴가 없으면 해당 부분 생략', () { expect(buildCaption(visit(name:'A카페')), startsWith('A카페\n#')); });
test('별점은 켰을 때만', () { expect(buildCaption(v5), isNot(contains('★'))); expect(buildCaption(v5, includeRating:true), contains('★★★★★')); });
test('태그는 중복 없이 15개까지', () { /* extraTags 30개 → '#' 개수 15 */ });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인 후 커밋 `"문구 초안"`

### Task 9: 공유 넘기기와 게시 상태

**Files:**
- Create: `lib/features/share/share_service.dart`
- Modify: `lib/screens/visit_detail_screen.dart` (게시 영역), `lib/screens/settings_screen.dart` (자주 쓰는 해시태그 묶음)
- Test: `test/features/share/share_service_test.dart`, `test/screens/visit_detail_share_test.dart`

**Interfaces:**
- Consumes: `buildCaption`, `VisitRepository.setPostStatus`, `GallerySource`
- Produces: `class ShareService { Future<void> shareVisit(Visit v, List<String> assetIds, String caption); }` — 문구를 클립보드에 복사하고 고른 사진(최대 10장)을 share_plus로 넘긴다. 공유 후 상세 화면에 채널별 `올렸음` 버튼이 나오고, 누르면 `posted`로 바뀐다. 앱이 자동으로 `posted`로 바꾸지 않는다.

- [ ] **Step 1: 실패하는 테스트 작성**

```dart
test('공유 전에 문구가 클립보드에 들어간다', () async { /* Clipboard mock == caption */ });
test('사진이 10장을 넘으면 앞의 10장만 넘긴다', () async { /* 12장 → 10 */ });
testWidgets('올렸음을 누르기 전에는 미게시', (t) async { /* 공유 후에도 find.text('미게시') */ });
testWidgets('올렸음을 누르면 게시됨', (t) async { /* tap → find.text('게시됨') */ });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인 후 커밋 `"공유 넘기기와 게시 상태"`

### Task 10: 저녁 알림, 백업, APK

**Files:**
- Create: `lib/features/notify/evening_reminder.dart`, `lib/features/backup/backup_service.dart`
- Modify: `lib/screens/settings_screen.dart`
- Test: `test/features/notify/evening_reminder_test.dart`, `test/features/backup/backup_service_test.dart`

**Interfaces:**
- Produces:
  - `String? reminderText(int draftCount)` — 0이면 `null`(알림 없음), 그 외 `"오늘 N곳 다녀오셨네요. 기록할까요?"`. 매일 20:00(KST)에 workmanager가 `GalleryScanner.draftsForDay`를 돌려 호출. 시각은 설정에서 변경.
  - `class BackupService { Future<String> exportJson(); Future<int> importJson(String json); }` — `{"version":1,"visits":[...],"trips":[...]}`. `importJson`은 추가한 기록 수를 돌려주고, 같은 `startUtc`+장소 이름은 건너뛴다.

- [ ] **Step 1: 실패하는 테스트 작성**

```dart
test('후보가 없으면 알림 없음', () => expect(reminderText(0), isNull));
test('후보 3곳', () => expect(reminderText(3), '오늘 3곳 다녀오셨네요. 기록할까요?'));
test('내보낸 것을 빈 DB에 들이면 같은 수', () async { /* export → 새 DB import == 원래 개수 */ });
test('두 번 들여도 중복이 생기지 않는다', () async { /* 두 번째 import == 0 */ });
test('형식이 깨진 파일은 FormatException', () async { /* importJson('{') throws */ });
```

- [ ] **Step 2:** FAIL 확인 → **Step 3:** 구현 → **Step 4:** PASS 확인
- [ ] **Step 5:** `flutter analyze` 경고 0, `flutter test` 전체 PASS
- [ ] **Step 6:** `flutter build apk --release --dart-define=KAKAO_REST_KEY=$KAKAO_REST_KEY` → `build/app/outputs/flutter-apk/app-release.apk` 생성 확인 후 커밋 `"저녁 알림, 백업, APK"`

## 사람이 준비할 것

- 카카오 개발자 사이트에서 발급한 REST API 키 (장소 후보 찾기에 사용). 없어도 앱은 동작하며 장소를 직접 입력하게 된다.
- 생활권(집) 위치: 첫 실행 때 설정 화면에서 지정한다.
