# SDD ledger — plan: docs/superpowers/plans/2026-12-16-travel-record-app-phase1.md

Pre-flight: Task 6 consumes PlaceService/GalleryScanner/VisitRepository as produced by Tasks 4-5; Task 8 consumes Visit from Task 1 — no conflicts found.
Ruling: 로컬에 Dart가 없어 테스트는 GitHub Actions에서만 실행 — RED 단계를 따로 관찰하지 못함 — 통과하는 테스트가 실제로는 아무것도 검증하지 않을 위험.
Ruling: android/ 폴더는 CI에서 flutter create로 생성(커밋하지 않음) — 로컬에서 생성 불가 — 매니페스트 수정이 필요한 Task 4에서 CI 패치 단계가 필요.
Ruling: Visit.menus를 List<MenuLine>(name, priceWon?)으로, Place.lat/lng를 nullable로 변경 — 설계서의 '가격은 켤 때만'과 '직접 입력 장소'를 표현하려면 필요 — 이후 작업의 시그니처가 계획서와 달라짐.
Ruling: phase1 브랜치에서 작업, 빈 저장소라 phase1이 기본 브랜치가 됨.
Ruling: package:flutter/material.dart가 3.47부터 폐기 예정(material_ui로 이전)이지만 3.50.3에 고정하고 그대로 사용 — 이전은 별도 작업 — Flutter를 올릴 때 import 일괄 교체 필요.
Task 1,2,3,8: complete (commits ..38da8a6, tests: CI run 49745170265 flutter test → 통과, APK 빌드 성공)
