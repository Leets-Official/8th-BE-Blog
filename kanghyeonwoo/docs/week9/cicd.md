# 9주차 Docker Compose & CI/CD

## 구성 한눈에 보기

```
PR ─────────────▶ ci.yml  : ./gradlew check bootJar → compose 파일 검증 → docker build (push 안 함)
강현우/main push ─▶ cd.yml  : build ─▶ deploy ─▶ (실패 시) notify-failure
                             │         │
                             │         └ SSH로 EC2 접속 → .env 작성 → compose pull → up -d --wait
                             └ Runner에서 jar·이미지 빌드 → Docker Hub push (태그: 커밋 SHA, latest)
```

| 파일 | 역할 |
| --- | --- |
| `docker-compose.yml` | 공통 설정: MySQL 8.4(`db`) + Spring Boot(`app`), healthcheck, 내부 네트워크, 볼륨 |
| `docker-compose.dev.yml` | 로컬: `build: .`로 이미지 생성, `dev` 프로필 |
| `docker-compose.prod.yml` | EC2: Docker Hub 이미지 pull, `prod` 프로필, 메모리 제한 |
| `.github/workflows/ci.yml` | PR 테스트·빌드 |
| `.github/workflows/cd.yml` | 이미지 push, EC2 배포, 커밋 SHA 롤백, Discord 실패 알림 |

### 보안 설계

- MySQL은 `ports:`가 없고 `internal: true` 네트워크에만 붙어 있어 EC2 밖에서 3306으로 접근할 수 없습니다.
- 비밀값은 `PROD_ENV_FILE` Secret에 있고, CD가 SSH 표준 입력으로 EC2의 `~/blog/.env`(권한 600)에 씁니다. 명령줄과 로그에는 남지 않습니다.
- 이미지에는 비밀값이 들어가지 않으므로 Docker Hub 저장소를 public으로 둬도 됩니다.
- Actuator는 `health`만 공개하고 상세 정보는 숨깁니다.

## 1. 로컬 실행

```bash
cd kanghyeonwoo
cp .env.compose.example .env.compose   # 값 채우기 (커밋 금지, .gitignore 대상)
./gradlew bootJar
docker compose --env-file .env.compose -f docker-compose.yml -f docker-compose.dev.yml up -d --build --wait
curl localhost:8080/actuator/health    # {"status":"UP",...}
docker compose --env-file .env.compose -f docker-compose.yml -f docker-compose.dev.yml down   # -v 붙이면 DB 삭제
```

## 2. 최초 1회 설정

### 2-1. Docker Hub

1. Docker Hub에서 저장소 `leets-blog`를 만듭니다(public).
2. Account settings → Personal access tokens에서 **Read & Write** 권한 토큰을 발급합니다.

### 2-2. GitHub (포크 `WooDDANG/8th-BE-Blog`)

CD는 Secrets를 가진 포크에서만 실행됩니다(`github.event.repository.fork` 조건). 원본 저장소에서는 CI만 돌고 CD는 건너뜁니다.

1. **Actions 탭 → 워크플로 활성화.** 포크는 기본값이 비활성입니다.
2. **Settings → Environments → New environment → `production`.**
3. **Settings → Secrets and variables → Actions**에 아래 값을 등록합니다.

| 종류 | 이름 | 값 |
| --- | --- | --- |
| Variable | `DOCKERHUB_USERNAME` | Docker Hub 사용자명(비밀이 아니라서 Variable로 등록합니다. Secret으로 두면 이미지 이름이 로그에서 `***`로 가려집니다) |
| Secret | `DOCKERHUB_TOKEN` | 2-1에서 발급한 토큰 |
| Secret | `EC2_HOST` | EC2 퍼블릭 IP 또는 DNS |
| Secret | `EC2_USER` | `ubuntu` |
| Secret | `EC2_SSH_KEY` | `.pem` 파일 전체 내용(`-----BEGIN` 줄부터 `END` 줄까지) |
| Secret | `PROD_ENV_FILE` | 아래 형식의 `.env` 전체 |
| Secret | `DISCORD_WEBHOOK_URL` | Discord 채널 설정 → 연동 → 웹후크 URL |

`PROD_ENV_FILE` 예시(값은 새로 생성):

```
MYSQL_PASSWORD=<openssl rand -hex 16>
MYSQL_ROOT_PASSWORD=<openssl rand -hex 16>
JWT_SECRET=<openssl rand -base64 48>
```

CLI로 등록하려면 값이 셸 기록에 남지 않도록 파일이나 표준 입력에서 읽습니다.

```bash
gh secret set EC2_SSH_KEY -R WooDDANG/8th-BE-Blog < ~/.ssh/<키>.pem
gh secret set PROD_ENV_FILE -R WooDDANG/8th-BE-Blog < prod.env    # 등록 후 prod.env 삭제
gh variable set DOCKERHUB_USERNAME -R WooDDANG/8th-BE-Blog --body <사용자명>
gh secret set DOCKERHUB_TOKEN -R WooDDANG/8th-BE-Blog            # 프롬프트에 붙여넣기
```

### 2-3. EC2 (7주차 인스턴스 재사용)

리전은 7주차와 같은 프로젝트 리전(`ap-southeast-2`)입니다. AWS Settings → View all projects → Overview → Additional Info → Region에서 확인할 수 있습니다.

1. 인스턴스를 시작합니다. **중지 후 시작하면 퍼블릭 IP가 바뀌므로** `EC2_HOST`를 다시 등록합니다.
2. SSH로 접속해 Compose 플러그인과 7주차 컨테이너를 정리합니다.

   ```bash
   sudo apt update && sudo apt install -y docker-compose-v2
   sudo docker compose version
   sudo docker ps            # 7주차 컨테이너가 8080을 쓰고 있으면 중지
   sudo docker stop <컨테이너> && sudo docker rm <컨테이너>
   ```

3. **스왑 1GB 추가(권장).** t3.micro는 메모리가 1GB이고, MySQL(~205MiB)과 앱(~320MiB)을 함께 띄우면 여유가 거의 없습니다.

   ```bash
   sudo fallocate -l 1G /swapfile && sudo chmod 600 /swapfile
   sudo mkswap /swapfile && sudo swapon /swapfile
   echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
   ```

4. **디스크 확인.** 기본 루트 볼륨은 약 7GB입니다. 7주차에 EC2에서 직접 빌드한 이미지와 빌드 캐시가 남아 있으면 MySQL 초기화가 `No space left on device`로 실패합니다. 첫 배포 때 실제로 겪은 문제라서 아래처럼 정리합니다. CD는 배포 후 `docker image prune -af`로 쓰지 않는 이미지를 지웁니다.

   ```bash
   df -h /
   sudo docker system df
   sudo docker image prune -af && sudo docker builder prune -af && sudo apt-get clean
   ```

5. 보안 그룹 인바운드: TCP 8080(앱), TCP 22(SSH). **3306은 열지 않습니다.**

> ⚠️ **SSH 22번 포트 트레이드오프.** GitHub 호스티드 Runner의 IP는 고정되어 있지 않아서 SSH 방식 CD를 쓰려면 22번을 `0.0.0.0/0`으로 열어야 합니다. Ubuntu AMI는 비밀번호 로그인이 꺼져 있고 키 인증만 허용하므로 과제 범위에서는 허용 가능한 수준입니다. 실서비스라면 아래 대안을 권장합니다.
> - **SSM Run Command + GitHub OIDC**: 22번을 아예 닫고, GitHub가 단기 IAM 역할로 `aws ssm send-command`를 호출합니다. 장기 키가 필요 없습니다.
> - 배포 직전에 Runner IP만 보안 그룹에 추가하고 끝나면 제거합니다. 이 방법은 AWS 자격 증명이 필요합니다.

## 3. 배포 · 롤백 · 실패 알림

| 목적 | 방법 |
| --- | --- |
| 정식 배포 | `강현우/main`에 push(포크 기준) |
| 머지 전 배포 테스트 | Actions → CD → Run workflow → 브랜치 `강현우/9주차` 선택, `image_tag` 비움 |
| 롤백 | Run workflow → `image_tag`에 이전 커밋 SHA 입력. 빌드 없이 그 이미지를 다시 배포합니다 |
| 실패 알림 확인 | Run workflow → `image_tag`에 존재하지 않는 SHA(예: `deadbee`) 입력. `pull` 단계에서 실패하고 Discord 알림이 옵니다. 기존 컨테이너는 그대로 유지됩니다 |

`up --wait`는 MySQL과 앱의 healthcheck가 모두 `healthy`가 될 때까지 기다립니다. 앱이 뜨지 않으면 배포 Job이 실패하고 컨테이너 상태와 로그를 출력한 뒤 알림을 보냅니다.

배포 확인:

```bash
curl http://<EC2_HOST>:8080/actuator/health
# 브라우저: http://<EC2_HOST>:8080/swagger-ui.html
```

## 4. 정리

- 스크린샷까지 끝나면 **EC2를 중지**합니다. 중지 상태에서도 EBS 볼륨 요금은 발생합니다. 완전히 정리하려면 인스턴스를 종료합니다.
- 서버의 DB까지 지우려면 `cd ~/blog && sudo docker compose -f docker-compose.yml -f docker-compose.prod.yml down -v`를 실행합니다.

## 5. MySQL 전환 시 바뀐 코드

7주차까지는 H2만 지원했기 때문에 MySQL에서 실패하는 H2 전용 SQL을 고쳤습니다.

| 위치 | H2 전용 | 변경 |
| --- | --- | --- |
| `schema.sql` | `GENERATED BY DEFAULT AS IDENTITY`, `TIMESTAMP WITH TIME ZONE`, `CREATE INDEX IF NOT EXISTS` | `schema-h2.sql`과 `schema-mysql.sql`로 분리하고 `spring.sql.init.platform`(`BLOG_DB_PLATFORM`)으로 선택 |
| `JdbcSearchStore` | `MERGE INTO ... KEY(...)` | 두 DB에서 모두 동작하는 `UPDATE` 후 0건이면 `INSERT` |
| `JdbcSearchStore.rebuildBuckets` | `DATE_TRUNC('MINUTE', ...)` | 분 단위 절삭을 Java에서 계산 |
| `ModerationSchemaMigration` | `ADD COLUMN IF NOT EXISTS` 등 | 옛 H2 파일 전용 업그레이드라서 H2에서만 실행. 그대로 두면 MySQL에서 **두 번째 배포부터** 앱이 기동에 실패합니다 |

MySQL 시간 컬럼은 `DATETIME(6)`이고, JDBC URL의 `connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true`로 UTC 기준으로 저장합니다.
