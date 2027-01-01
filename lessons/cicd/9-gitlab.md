# 5.9 GitLab CI

**จบตอนนี้ทำได้:** อ่านและเขียน `.gitlab-ci.yml` ได้ รันในเครื่องตัวเองโดยไม่ต้องมีบัญชี และแปลงไปมาระหว่าง GitHub Actions, GitLab CI และ Jenkins ได้

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมง · **ต้องรู้ก่อน:** 5.1–5.5

## 1. ทำไมต้องรู้สองตัว

หลายบริษัทใช้ GitLab เพราะติดตั้งในเครื่องตัวเองได้ และรวมโค้ด, CI, registry ไว้ที่เดียว ข่าวดีคือสิ่งที่เรียนมาใช้ได้เกือบหมด ต่างที่ชื่อและค่าเริ่มต้นไม่กี่จุด และ **ค่าเริ่มต้นที่ต่างกันนี่เองที่ทำให้คนย้ายมาพลาด**

| แนวคิด | GitHub Actions | GitLab CI | Jenkins |
|---|---|---|---|
| ไฟล์ | `.github/workflows/*.yml` | `.gitlab-ci.yml` ไฟล์เดียว | `Jenkinsfile` |
| เครื่องที่รัน | runner | runner | agent |
| เลือกเครื่อง | `runs-on` | `tags` | `agent { label }` |
| รันใน image | `container` | `image` (ปกติ) | `agent { docker }` |
| จัดลำดับ | `needs` | `stages` หรือ `needs` | `stages` ตามที่เขียน |
| เงื่อนไข | `if` | `rules` | `when` |
| คำสั่ง | `run` | `script` | `sh` |
| ทำหลังจบ | `if: failure()` | `after_script`, `when: on_failure` | `post` |
| บริการข้างเคียง | `services` | `services` | เปิดเอง |
| กันรันซ้อน | `concurrency` | `resource_group`, `interruptible` | `disableConcurrentBuilds` |
| อนุมัติ | environment | `when: manual` | `input` |
| commit SHA | `github.sha` | `$CI_COMMIT_SHA` | `env.GIT_COMMIT` |
| ใช้ซ้ำ | action, reusable workflow | `include`, component | plugin, shared library |
| ดึงโค้ด | ต้องสั่ง | **ให้เอง** | ให้เอง |
| ไฟล์ข้าม job | ต้องสั่งทั้งสองฝั่ง | **artifact ไปถึง stage ถัดไปเอง** | `stash` |

สองแถวท้ายที่เป็นตัวหนาคือจุดที่ GitLab สั้นกว่า

## 2. ไฟล์จริง

[`labs/cicd/gitlab/.gitlab-ci.yml`](../../labs/cicd/gitlab/.gitlab-ci.yml) ทำงานเดียวกับ `demo-ci` อ่านทีละส่วน

```yaml
stages: [check, build]

workflow:
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH

default:
  image: python:3.13-slim
```

- `stages` คือลำดับใหญ่ job ใน stage เดียวกันทำพร้อมกัน stage ถัดไปรอให้ครบก่อน
- `workflow: rules` ตัดสินว่าจะสร้าง pipeline ไหม สองเงื่อนไขนี้คือ "merge request หรือ default branch" ถ้าไม่เขียน จะได้ pipeline ซ้ำสองอันเมื่อ push ไปที่ branch ที่มี merge request อยู่
- `image` คือจุดต่างใหญ่ที่สุด **job ของ GitLab มักรันใน container** จึงไม่ต้องมี `setup-python` แค่ใช้ image ของ Python

```yaml
.python: # ชื่อขึ้นต้นด้วยจุด = แม่แบบ ไม่ถูกรันเอง
  variables:
    PIP_CACHE_DIR: $CI_PROJECT_DIR/.cache/pip
  cache:
    key:
      files: [requirements.txt, requirements-dev.txt]
    paths: [.cache/pip]
  before_script:
    - pip install --quiet --root-user-action=ignore -r requirements-dev.txt

lint:
  extends: .python
  stage: check
  script:
    - ruff check .
```

- ตัวที่ขึ้นต้นด้วยจุดคือแม่แบบ `extends` ดึงมาใช้ แก้เรื่องเขียนซ้ำได้ในไฟล์เดียว
- cache เก็บได้เฉพาะของที่อยู่ **ในโฟลเดอร์โปรเจกต์** จึงต้องย้ายที่เก็บของ pip เข้ามา
- `key: files` สร้าง key จากเนื้อหาไฟล์ หลักเดียวกับ `hashFiles`

```yaml
test:
  extends: .python
  stage: check
  services:
    - redis:8-alpine
  variables:
    REDIS_URL: redis://redis:6379/0
  script:
    - pytest -q --junitxml=report.xml
  artifacts:
    when: always
    expire_in: 1 week
    reports:
      junit: report.xml
```

**ดู `REDIS_URL` ให้ดี ที่นี่ใช้ `redis` ไม่ใช่ `localhost`** เพราะ job รันใน container วงเดียวกับ Redis ตรงข้ามกับ GitHub ที่ step รันบนเครื่องโดยตรง (ตอน 5.4) และ `reports: junit` ทำให้ผล test ไปโผล่ในหน้า merge request เอง

```yaml
build-image:
  stage: build
  image: docker:29
  services: ["docker:29-dind"]
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
  script:
    - echo "$CI_REGISTRY_PASSWORD" | docker login "$CI_REGISTRY" -u "$CI_REGISTRY_USER" --password-stdin
    - docker build --build-arg APP_VERSION="$CI_COMMIT_SHA" -t "$CI_REGISTRY_IMAGE:$CI_COMMIT_SHA" .
    - docker push "$CI_REGISTRY_IMAGE:$CI_COMMIT_SHA"
```

`dind` (Docker-in-Docker) เปิด Docker อีกตัวให้ job ใช้ build runner ต้องเปิดโหมด privileged ซึ่งเป็นสิทธิ์ที่สูงมาก ตัวแปร `CI_REGISTRY_*` GitLab เตรียมให้

> **ชื่อ job บางชื่อใช้ไม่ได้** ร่างแรกของเราตั้งชื่อ job นี้ว่า `image` ซึ่งเป็นคำสงวน เครื่องมือล้มด้วยข้อความที่ไม่ช่วยอะไรเลย: `TypeError: Cannot read properties of undefined` ชื่ออื่นที่ห้ามใช้ เช่น `services`, `stages`, `variables`, `cache`, `include`

## 3. รันในเครื่อง

[`gitlab-ci-local`](https://github.com/firecow/gitlab-ci-local) อ่านไฟล์แล้วรันด้วย Docker ในเครื่องเรา ต้องมี Node.js และ `rsync`

```bash
npm install --global gitlab-ci-local
cp labs/cicd/gitlab/.gitlab-ci.yml ~/my-demo/   # repo ที่มีแอปอยู่ที่ root
cd ~/my-demo
gitlab-ci-local --list
gitlab-ci-local lint test
```

```console
name         description  stage  when        allow_failure  environment  needs
lint                      check  on_success  false
test                      check  on_success  false
build-image               build  on_success  false
```

```console
test started service image: redis:8-alpine with aliases: redis in 263 ms
test service image: redis:8-alpine healthcheck passed in 1.56 s
lint $ ruff check .
lint > All checks passed!
lint finished in 9.01 s
test $ pytest -q --junitxml=report.xml
test > 10 passed in 0.32s
test finished in 12 s

 PASS  lint
 PASS  test
```

**10 passed ไม่มี skipped** แปลว่า integration test ต่อ Redis ได้จริง บรรทัดของสอง job สลับกันเพราะทำพร้อมกัน

เครื่องมือนี้เป็นของชุมชน ไม่ใช่ของ GitLab ไฟล์ที่ผ่านที่นี่อาจต่างจากของจริงในเรื่อง `rules`, สิทธิ์ และตัวแปรบางตัว ใช้ **CI/CD → Editor → Validate** ในหน้าเว็บตรวจซ้ำได้

## 4. ค่าเริ่มต้นที่ต่างจาก GitHub

ลองรันจริงทีละข้อ

**Artifact ไปถึง stage ถัดไปเอง**

```yaml
make:
  stage: build
  script:
    - echo "42 passed" > report.txt
    - echo "VERSION=1.0.$CI_PIPELINE_IID" >> build.env
  artifacts:
    paths: [report.txt]
    reports:
      dotenv: build.env      # ส่งตัวแปรข้าม job

use:
  stage: use
  script:
    - cat report.txt
    - echo "version=$VERSION"
```

```console
use > 42 passed
use > version=1.0.0
```

ถ้าไม่อยากรับ ใส่ `dependencies: []` จะได้ `can't open 'report.txt'` แบบที่คุ้นเคย

**`script` ทุกบรรทัดอยู่ใน shell เดียวกัน**

```console
two-lines $ cd /tmp
two-lines $ pwd
two-lines > /tmp
```

`cd` ติดไปบรรทัดถัดไป ต่างจาก step ของ GitHub และ `sh` ของ Jenkins ที่เริ่มใหม่ทุกครั้ง แต่ข้าม job ก็หายเช่นกัน

**`after_script` ทำเสมอแม้พัง** แต่เป็น shell ใหม่ ตัวแปรที่ตั้งใน `script` ไม่ติดมา

```console
after $ exit 3
after Running after script...
after > สถานะ failed
```

## 5. เงื่อนไขและการอนุมัติ

```yaml
deploy-production:
  stage: deploy
  environment: production
  resource_group: production
  rules:
    - if: $CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH
      when: manual
  script:
    - ssh "$SSH_TARGET" "deploy $CI_COMMIT_SHA"
```

- `rules` อ่านจากบนลงล่าง **ข้อแรกที่ตรงชนะ** ไม่ตรงเลยแปลว่าไม่สร้าง job
- `when: manual` ต้องมีคนกดเล่น
- `resource_group` ทำทีละงาน เทียบได้กับ `concurrency` แบบไม่ยกเลิก
- ของเก่าใช้ `only` / `except` เจอแล้วอ่านออกก็พอ เขียนใหม่ใช้ `rules`

**ตัวแปรลับ** ตั้งที่ Settings → CI/CD → Variables มีสองสวิตช์ที่คนสับสน

| สวิตช์ | ทำอะไร |
|---|---|
| **Masked** | ปิดค่าใน log เท่านั้น |
| **Protected** | ส่งให้เฉพาะ branch หรือ tag ที่ตั้งเป็น protected |

กุญแจ production ต้องเปิด **ทั้งสอง** ถ้าเปิดแค่ Masked ทุก branch ก็หยิบไปใช้ได้ ถ้าเปิด Protected แล้วตัวแปรว่างเปล่าใน branch ของตัวเอง นั่นคือทำงานถูกแล้ว ([เอกสาร](https://docs.gitlab.com/ci/variables/))

## 6. แปลงไฟล์ไปมา

ลำดับที่ได้ผล

1. เขียนรายการขั้นตอนเป็นภาษาคน ไม่ดูไวยากรณ์
2. ย้ายคำสั่งเป็น script ก่อน เหลือให้ YAML แค่เรียก
3. แปลงทีละ job ด้วยตารางในหัวข้อ 1
4. ไล่ค่าเริ่มต้นที่ต่าง: checkout, artifact, `localhost` กับชื่อ service, shell
5. ตรวจเรื่องสิทธิ์และความลับใหม่ทั้งหมด ส่วนนี้แปลงตรง ๆ ไม่ได้
6. **ทำให้พังโดยตั้งใจ** เพื่อพิสูจน์ว่าของใหม่แดงเป็น

## 7. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

- **รันจริงด้วย `gitlab-ci-local` 4.79:** job `lint`, `test` และทุกตัวอย่างในหัวข้อ 4
- **ยังไม่ได้รัน:** `build-image`, หัวข้อ 5 และทุกอย่างบน GitLab จริง

## แบบฝึก

1. คัดลอก `labs/demo` ไปเป็น repo ใหม่ วางไฟล์ GitLab แล้วรัน `gitlab-ci-local lint test` ให้ผ่าน
2. แปลง job `consume` จาก `actions-lab.yml` เป็น GitLab CI
3. เพิ่ม job ที่รันเฉพาะเมื่อไฟล์ `Dockerfile` เปลี่ยน ใช้ `rules: changes`
4. **ทำให้พัง:** เปลี่ยน `REDIS_URL` เป็น `localhost` แล้วอธิบาย error
5. **ทำให้พัง:** ตั้งชื่อ job ว่า `cache`
6. **โจทย์ซ่อม:** job deploy มี `rules` สองข้อ ข้อแรก `when: on_success` ไม่มี `if` ข้อสองเป็น `if: $CI_COMMIT_BRANCH == "main"` กับ `when: manual` ทำไมขึ้น production เองทุก branch

<details><summary>แนวตอบข้อ 6</summary>

ข้อแรกไม่มีเงื่อนไขจึงตรงเสมอ และข้อแรกที่ตรงชนะ ข้อสองไม่เคยถูกอ่าน ให้เอาข้อที่แคบที่สุดขึ้นก่อน และไม่ต้องมีข้อที่ไม่มี `if`
</details>

## เช็กความเข้าใจ

1. ทำไม GitLab ใช้ `redis:6379` แต่ GitHub ใช้ `localhost:6379`
2. `needs` ของ GitHub ใกล้กับอะไรใน GitLab
3. Masked กับ Protected ต่างกันอย่างไร
4. ย้ายจาก GitHub มา GitLab ขั้น checkout ไปไหน

<details><summary>เฉลย</summary>

1. job ของ GitLab อยู่ใน container วงเดียวกับ service ส่วน step ของ GitHub อยู่บนเครื่องข้างนอก
2. `needs` เช่นกัน หรือใช้ `stages` เมื่อจัดลำดับเป็นชุด
3. Masked ปิดใน log, Protected จำกัดว่า branch ไหนได้ค่า
4. GitLab ดึงโค้ดให้เองก่อนเริ่มทุก job
</details>

## อ่านต่อ

- [CI/CD YAML syntax reference](https://docs.gitlab.com/ci/yaml/)
- [Migrate from GitHub Actions](https://docs.gitlab.com/ci/migration/github_actions/)
- [Merge request pipelines](https://docs.gitlab.com/ci/pipelines/merge_request_pipelines/)

[← 5.8](8-debug.md) · [ถัดไป: 5.10 Jenkins →](10-jenkins-start.md)
