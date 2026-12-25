릴리스·버전·패키징·정보 창·아이콘·라이선스·UI/UX·글꼴·언어·테마는
https://github.com/jejezz/application-release-templates/tree/main/conventions
규약을 따른다. 이 앱에 적용된 규약 버전: conventions-v1

- 아이콘은 현재 빗자루 그림 위에 도장이다(2026-12-18, 규약 icons.md의 "도장 방식"). `python3 tool/icon/make_broom_icon.py`가 만든다. 소품 그림 원본은 `assets/icon/source_prop.png`(Icons8)이고 스크립트가 그 위에 도장을 붙여 `source_glyph.png`를 만든다. 판은 크림색 단색, Windows·Linux는 판 없이 모양만. 도장은 모든 앱이 같은 크기(마스터 1024px에서 388px)다. 손으로 고치지 않는다. `generate_icons.py`는 공통 파일 사본이라 건드리지 않는다. 고양이 원본·`cat.json`은 쓰지 않는다.

# Daylight Broom

캐시·임시 파일·개발 도구 찌꺼기를 치우고(정크 정리), 앱을 남은 파일까지 제거하고(앱 제거, 현재 macOS만),
다운로드 폴더 등을 규칙(확장자·이름·크기·경과 일수)에 따라 자동 분류·정리하는(자동 정리)
상주형(트레이/메뉴바) 유틸리티. 개요 화면에서 디스크 사용량을 보여 준다. 대상 플랫폼: macOS, Windows (Linux 없음).
Stevedore(규칙 정리)와 MacBroom(정크·앱 제거·디스크 링·UI)을 합친 앱이다. 화면은 규약 테마(Saturn) 위에
`BroomStyle`(`lib/theme/broom_style.dart`, 글래스·그라디언트·글로우)을 얹은 것이고, 위젯은 `lib/ui/broom/`에 있다.

- 표시 이름 `Daylight Broom`, 패키지 `daylight_broom`, 식별자 `art.zoomon.daylightbroom`
- 규칙 정리의 삭제는 항상 휴지통으로 보낸다. 규칙 저장 전 dry-run 미리보기와 이동 이력(되돌리기)을 제공한다.
- 정크 정리(캐시·임시 파일·개발 도구 찌꺼기, `lib/cleaner/`)는 용량을 바로 확보하려고 **영구 삭제**한다. 이 경로만 예외이며, 항상 확인 창을 거치고 스캔 루트 밖의 경로는 `PermanentDeleter`가 거부한다. 스캔 대상은 `lib/cleaner/scan_target.dart`의 목록이 전부다(OS별 경로, 항목 추가 시 `target_labels.dart`와 arb도 함께).
- 앱 제거(`lib/uninstaller/`, 현재 macOS만)는 앱과 남은 파일을 **휴지통**으로 보낸다(영구 삭제 아님). 번들 id로 찾은 남은 파일만 미리 선택하고 이름으로 찾은 것은 사용자가 고른다. 자기 자신(`AppIdentity.bundleId`)은 목록에서 뺀다.
- 중복 파일(`lib/duplicates/`)은 사용자가 고른 폴더를 별도 isolate 에서 크기 → 앞 64KB 해시 → 전체 SHA-256 순으로 비교하고, 묶음을 찾는 대로 화면에 붙인다(정지하면 찾은 것을 남긴다). 삭제는 **휴지통**이며 묶음마다 하나는 반드시 남긴다. 숨김 폴더와 `.app` 같은 패키지 안은 보지 않는다. 폴더는 고르기 창 외에 끌어다 놓기(`desktop_drop`, 페이지 어디든)로도 받고, 놓는 즉시 찾는다.
- 기록은 `history.json` 하나에 모두 남기되, 화면마다 제 것만 보이고 지운다(`HistoryKind.tidy`·`cleanup`·`duplicate`): 규칙 정리는 자동 정리, 정크·앱 제거는 개요, 중복 파일은 중복 파일 화면. 지울 때 되돌린 항목은 `hidden`으로 남긴다(재시작 뒤 규칙이 다시 옮기지 않게).
- 다운로드 중인 임시 파일(`.crdownload`, `.download`, `.part`)은 건드리지 않고, 크기가 안정된 뒤 처리한다.
- 아이콘 글리프는 Icons8 broom (`assets/icon/source_glyph.svg`), 고양이 판 색은 `assets/icon/cat.json`(hue 124). 고양이 원본은 유료 자산이라 저장소에 없어, `python3 tool/icon/generate_icons.py <icons8-grinning-cat-1024.png>`를 다시 돌리려면 원본 경로가 필요하다(templates 저장소 `common/tool/icon/`에 있다). 소품(큰 그림, 중앙) + 고양이 배지(오른쪽 아래) 방식이다(conventions/icons.md, 2026-11-04). 트레이 아이콘(`assets/tray/`)도 함께 갱신.
- 옛 이름 Stevedore에서 넘어온 사용자를 위해 첫 실행 때 `LegacyMigration`(`lib/system/legacy_migration.dart`)이 옛 설정 폴더·저장 값을 옮기고, 옛 로그인 항목은 지우기만 한다(새 항목은 켜지 않는다). 옛 식별자 `art.zoomon.stevedore`는 이 코드 밖에서 쓰지 않는다.
- 로그인 시 자동 실행(시스템 상주)은 **기본 꺼짐**이며 설정 → 정리 또는 트레이 메뉴에서 켠다. 이 스위치가 상주 여부 전체를 정한다: 켜면 트레이 아이콘을 두고 창을 닫아도 숨기기만 하며, 끄면 아이콘이 없고 창을 닫으면 앱이 끝난다(`TrayController.resident`). 디버그 빌드는 등록된 경로를 자기 exe 로 고치지 않는다(`refreshOnInit`). macOS는 `~/Library/LaunchAgents/art.zoomon.daylightbroom.plist`, Windows는 HKCU `Run` 키에 `--background` 인자로 등록한다. 이 인자로 시작하면 창 없이 트레이에서만 뜬다 (macOS는 `MainFlutterWindow.swift`가 실행 인자를 Dart로 전달하고 창을 숨긴 채 시작).

## 다른 PC에서 확인할 것 (2026-12-18)

- 중복 파일의 "백업 폴더로 옮기고 삭제"(`DuplicateController.backupSelected`, 고른 폴더 이름·하위 경로를 백업 폴더 아래에 그대로 두고 원래 자리에서는 영구 삭제)는 UI·번역까지 넣어 staging에 올렸다.
  이 PC에서 `flutter analyze`(경고·오류 없음)와 `flutter test`(전부 통과)는 돌렸다. 다른 PC에서 `flutter analyze`·`flutter test`를 다시 돌리고, 실제 화면에서 백업 폴더 고르기·확인 창·이력 문구를 눈으로 확인한다. 이 항목은 확인 뒤 지운다.

## TODO: Windows에서 할 일 (2026-12-25)

끝낸 항목은 지운다. 고칠 것이 나오면 worktree 브랜치에서 고쳐 `staging`에 병합한다.

확인 (PR #49, macOS에서는 자동 테스트와 화면 확인을 마쳤다):

- [ ] `flutter analyze`와 `flutter test`를 돌린다 (macOS에서 242개 통과).
- [ ] 중복 파일: 드라이브 루트(`E:\` 등)를 검사하고 다른 드라이브의 폴더로 백업하면 `백업 폴더\E\…` 아래로 옮겨진다. 시험용 파일로 한다(원래 자리에서는 사라진다).
- [ ] 휴지통으로 보낸 뒤와 보내는 중에 정지한 뒤, `%TEMP%`에 `daylight_broom_trash_` 폴더가 새로 남지 않는다.
- [ ] 자동 정리: "하위 폴더 포함" 규칙을 켜고 하위 폴더에 새 파일을 넣으면 정리된다.
- [ ] 자동 정리: 감시 폴더에 파일 수천 개를 한꺼번에 풀어도 계속 동작한다(알림 버퍼가 넘쳐 감시가 끊기면 다시 건다, `TidyEngine._connectWatchers`).
- [ ] 단추: Tab 초점 윤곽선과 Enter·Space, 내레이터가 단추로 읽는지 본다.

구현 (PR #49 릴리스 뒤에 시작한다. 참고 구현은 포크 `sglee-dev/daylight-broom`의 커밋 `5c703f5`):

- [ ] 디스크 분석이 잠긴 파일(`pagefile.sys` 등)을 합계에서 빼는 문제: 폴더 열거 API(`FindFirstFileExW`)가 주는 크기를 쓰고 여러 isolate로 나눠 읽는다. 실패하면 지금 방식으로 다시 훑는다.
- [ ] 위와 **함께** `pagefile.sys`·`hiberfil.sys`·`swapfile.sys`를 `isProtectedPath`에 넣고, "가장 큰 파일" 행도 이 함수를 확인해 삭제 단추를 숨긴다. 따로 넣으면 이 파일들에 삭제 단추가 생긴다.
- [ ] (선택) 정크 스캔의 폴더 크기 계산에도 같은 API를 쓴다.
- [ ] (보류) 중복 파일 해시 병렬화: 참고 구현은 작업 isolate가 죽으면 남은 파일을 "읽지 못함"으로 처리하고 정상 완료로 끝낸다. 이를 고치고, macOS에도 적용되는 코드이므로 macOS와 HDD에서도 잰 뒤 정한다.
