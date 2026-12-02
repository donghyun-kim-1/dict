# 네이버사전

메뉴 막대에서 바로 여는 네이버 영어사전입니다. 아이콘을 누르면 사전이 패널로 열립니다.

- 왼쪽 클릭: 사전 패널 열기/닫기
- 오른쪽 클릭(또는 Control-클릭): 정보, 환경설정, 종료 메뉴
- 환경설정: 로그인 시 자동 실행
- 사전 페이지의 로그인은 별도 창에서 열리고, 그 밖의 링크는 기본 브라우저로 넘어갑니다.
- 패널을 닫고 1시간이 지나면 웹 페이지를 내려 메모리를 돌려주고, 다시 열 때 새로 불러옵니다.

## 빌드

Apple silicon Mac, macOS 14 이상, Swift 6 툴체인이 필요합니다. 테스트 실행에는 Xcode가 필요합니다.

```sh
make test   # 단위·통합 테스트
make app    # build/NaverDict.app 생성 (릴리스 빌드, 임시 서명, 샌드박스)
make run    # 생성 후 실행
make dist   # 설치용 디스크 이미지 build/NaverDict-<버전>.dmg 생성 (Apple silicon 전용)
```

디스크 이미지를 열고 앱을 Applications 폴더로 끌어다 놓으면 설치됩니다. 임시 서명만 되어 있어서, 다른 Mac으로 내려받아 옮긴 경우에는 Gatekeeper가 실행을 막습니다. 배포하려면 `SIGN_IDENTITY`에 Developer ID 인증서를 지정해 서명하고 공증을 받아야 합니다.

`Tools/assemble-app.sh`는 환경 변수로 조정합니다.

| 변수 | 기본값 | 뜻 |
| --- | --- | --- |
| `CONFIG` | `release` | `debug` 또는 `release` |
| `ARCHS` | 이 Mac의 아키텍처 | 빌드할 아키텍처. 예: `arm64` |
| `OUTPUT` | `build` | 앱 번들을 둘 폴더 |
| `SIGN_IDENTITY` | `-` | 코드 서명 ID. `-`는 임시(ad hoc) 서명 |
| `SANDBOX` | `1` | `0`이면 App Sandbox 권한 없이 서명 |

## 구조

```
Sources/DictKit/      앱의 모든 코드
  Model/              사전 사이트 정보, 새 창 요청 판정 (UI 없음)
  Panel/              패널, 웹 페이지, 로그인 창
  Windows/            환경설정, 정보 창
  App/                메뉴 막대 아이콘, 메뉴, 문자열, 조립
Sources/NaverDict/    실행 파일 (실행 루프만 시작)
Tests/DictKitTests/   테스트
Bundle/               Info.plist, 권한, 번역, 아이콘
Tools/                앱 번들 조립, 디스크 이미지, 아이콘 생성 스크립트
```

- 앱 이름·버전·번들 ID·저작권 문구는 `Bundle/Info.plist`에 있습니다.
- 한국어 문구는 `Bundle/ko.lproj/Localizable.strings`에 있고, 영어 문구가 키를 겸합니다.
- 아이콘은 `Tools/draw-icon.swift`가 도형으로 그립니다. 고친 뒤 `make icon`으로 다시 만듭니다.

## 라이선스

[MIT 라이선스](LICENSE)로 배포합니다.
