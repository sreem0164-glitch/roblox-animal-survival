# Rojo 설치와 연결 (Windows, 처음 하는 사람 기준)

Rojo는 VS Code에 있는 코드 파일을 Roblox Studio로 실시간 전달하는 도구다.
두 가지가 필요하다: **Rojo 프로그램**(내 컴퓨터) + **Rojo 플러그인**(Studio 안).

> 이 프로젝트는 Rojo 7.7.0으로 빌드를 확인했다 (클라우드에서 `rojo build` 성공).

## 1. 미리 설치할 것
1. **Roblox Studio** — https://create.roblox.com 에서 설치 후 로그인
2. **Git** — https://git-scm.com 에서 Windows용 설치 (설정은 전부 기본값)
3. **VS Code** — 이미 있음

## 2. 프로젝트 받기
VS Code → 메뉴 `Terminal` → `New Terminal` 에서:

```
git clone https://github.com/sreem0164-glitch/roblox-animal-survival
cd roblox-animal-survival
git checkout claude/lucid-pascal-0p2ooe
```

나중에 새 코드를 받을 때는 `git pull` 만 하면 된다.

## 3. Rojo 설치 (둘 중 하나)

### 방법 A: 직접 내려받기 (제일 단순)
1. https://github.com/rojo-rbx/rojo/releases 에서 `rojo-7.7.0-windows-x86_64.zip` 을 받는다
2. 압축을 풀어 `rojo.exe` 를 프로젝트 폴더(`roblox-animal-survival`)에 넣는다
   (`.gitignore`에 등록돼 있어서 Git에는 올라가지 않는다)
3. 터미널에서 확인:
   ```
   .\rojo.exe --version
   ```
   `Rojo 7.7.0` 처럼 나오면 성공

### 방법 B: Rokit (도구 관리자, Roblox 공식 문서가 안내하는 방식)
Rokit을 설치한 뒤 프로젝트 폴더에서:
```
rokit add rojo-rbx/rojo
rokit install
```
이 방법이면 `rojo` 로 바로 실행된다 (`.\rojo.exe` 대신).

## 4. Studio 플러그인 설치
터미널에서:
```
.\rojo.exe plugin install
```
Studio를 껐다 켜면 상단 `Plugins` 탭에 **Rojo** 버튼이 생긴다.
(Creator Store에서 "Rojo"를 검색해 설치해도 된다. 프로그램과 플러그인의 큰 버전(7)이 같아야 한다.)

## 5. 연결하고 실행하기
1. 터미널에서 (이 창은 켜 둔다):
   ```
   .\rojo.exe serve
   ```
2. Studio → `New` → **Baseplate** 템플릿으로 새 장소를 연다
3. `Plugins` 탭 → `Rojo` → **Connect** (기본 주소 `localhost:34872`)
4. Explorer 창에 `ServerScriptService > Server`, `ReplicatedStorage > Shared`, `StarterPlayer > StarterPlayerScripts > Client` 가 생기면 연결 성공
5. **Play** (F5) 를 누른다

맵(땅, 나무, 기지, 원숭이 요새)은 Play를 누르면 코드가 자동으로 만든다. 기본 Baseplate와 SpawnLocation은 코드가 지운다.

## 6. 주의
- Rojo는 연결된 폴더 안의 내용을 코드 파일로 덮어쓴다. **Studio에서 그 폴더 안 스크립트를 직접 고치지 말고 VS Code에서 고친다.**
- Studio에서 만든 장소 파일(.rbxl)은 Git에 올리지 않는다 (`.gitignore`에 등록됨).
- 오류는 Studio `View` → `Output` 창에서 본다. 오류가 나면 그 내용을 그대로 복사해서 Claude에게 주면 된다.

## 7. (선택) VS Code 확장
- **Luau Language Server** — 코드 오류 표시, 자동완성
- **Rojo** — 버튼으로 serve 시작/중지
