# SDD ledger — plan: docs/superpowers/plans/2026-12-16-travel-record-app-phase1.md

Pre-flight: Task 6 consumes PlaceService/GalleryScanner/VisitRepository as produced by Tasks 4-5; Task 8 consumes Visit from Task 1 — no conflicts found.
Ruling: 로컬에 Dart가 없어 테스트는 GitHub Actions에서만 실행 — RED 단계를 따로 관찰하지 못함 — 통과하는 테스트가 실제로는 아무것도 검증하지 않을 위험.
Ruling: android/ 폴더는 CI에서 flutter create로 생성(커밋하지 않음) — 로컬에서 생성 불가 — 매니페스트 수정이 필요한 Task 4에서 CI 패치 단계가 필요.
Ruling: Visit.menus를 List<MenuLine>(name, priceWon?)으로, Place.lat/lng를 nullable로 변경 — 설계서의 '가격은 켤 때만'과 '직접 입력 장소'를 표현하려면 필요 — 이후 작업의 시그니처가 계획서와 달라짐.
Ruling: phase1 브랜치에서 작업, 빈 저장소라 phase1이 기본 브랜치가 됨.
Ruling: package:flutter/material.dart가 3.47부터 폐기 예정(material_ui로 이전)이지만 3.50.3에 고정하고 그대로 사용 — 이전은 별도 작업 — Flutter를 올릴 때 import 일괄 교체 필요.
Task 1,2,3,8: complete (commits ..38da8a6, tests: CI run 49745170265 flutter test → 통과, APK 빌드 성공)
Ruling: drift 대신 JSON 파일 저장(VisitStore) — 코드 생성 단계가 없어 CI에서 검증하기 쉽고 개인용 기록 수(수천 건 이하)에 충분 — 기록이 수만 건이 되면 느려져 SQLite로 옮겨야 함.
Ruling: riverpod 없이 AppDeps를 생성자로 전달 — 화면 수가 적음 — 화면이 늘면 전달이 번거로워짐.
Ruling: 오늘 화면은 '기록·버린 사진이 든 후보를 숨김' 대신 그 사진을 묶기 전에 제외 — 같은 장소에서 나중에 찍은 사진이 숨겨지지 않게 — 한 방문이 두 기록으로 나뉠 수 있음.
Ruling: 타임라인 목록·검색과 상세 화면의 문구 복사를 Task 6과 함께 구현(지도와 여행 저장은 Task 7에 남김).
Task 4,5,6 (+타임라인 목록): complete (commit 15bdd32, CI run 49746890516: flutter test 62개 통과, APK 49.3MB 빌드 — 첫 시도는 Maven Central 429로 실패해 재실행)
