# 5.4 Test ใน CI ให้เชื่อถือได้

**จบตอนนี้ทำได้:** รัน integration test กับ Redis จริงบน CI หาและแก้ flaky test เก็บรายงานให้คนอ่าน และบังคับว่าไม่ผ่านคือ merge ไม่ได้

**เวลา:** ประมาณ 2 ชั่วโมง + แบบฝึก 1 ชั่วโมงครึ่ง · **ต้องรู้ก่อน:** [5.3](3-actions.md)

## 1. Test ที่ดีใน CI ต้องมีสามอย่าง

pipeline มีค่าเท่ากับความเชื่อถือที่คนมีต่อมัน ถ้าแดงแล้วคนในทีมพูดว่า "กดรันใหม่เดี๋ยวก็หาย" แปลว่าหมดค่าไปแล้ว สิ่งที่ต้องมีคือ

1. **แดงเมื่อพังจริง** ไม่หลุด (pipe ในตอน 5.3 คือตัวอย่างของการหลุด)
2. **เขียวเมื่อไม่พัง** ไม่สุ่ม
3. **บอกได้ว่าพังที่ไหน** โดยไม่ต้องเดา

## 2. ให้ test คุยกับ Redis จริง

ใน 5.1 เราเห็นแล้วว่า unit test ผ่านทั้งที่ต่อ Redis ไม่ได้ จึงเพิ่ม test ที่ใช้ของจริงหนึ่งข้อ ดู [`test_integration.py`](../../labs/demo/test_integration.py)

```python
pytestmark = pytest.mark.skipif(not os.environ.get("REDIS_URL"), reason="ไม่ได้ตั้ง REDIS_URL")


def test_link_survives_app_restart():
    created = create_app(make_store()).test_client().post("/links", json={"url": "https://example.com/a"})
    link_id = created.get_json()["id"]

    # แอปตัวใหม่ ต่อ Redis ตัวเดิม ต้องยังเห็นลิงก์
    opened = create_app(make_store()).test_client().get(f"/links/{link_id}")
    assert opened.headers["Location"] == "https://example.com/a"
```

สิ่งที่ test นี้พิสูจน์คือ **ข้อมูลไม่ได้อยู่ใน memory ของแอป** ซึ่ง unit test พิสูจน์ไม่ได้เลย และมันข้ามตัวเองเมื่อไม่มี Redis คนที่เพิ่ง clone มาจึงรัน `pytest` ผ่านได้ทันที

บน CI เปิด Redis ด้วย **service container** คือ container ที่ GitHub เปิดไว้ข้าง ๆ job และปิดให้เมื่อจบ

```yaml
  integration:
    runs-on: ubuntu-latest
    services:
      redis:
        image: redis:8-alpine
        ports: ["6379:6379"]
        options: >-
          --health-cmd "redis-cli ping"
          --health-interval 2s
          --health-retries 10
    steps:
      # checkout, setup-python, pip install
      - env:
          REDIS_URL: redis://localhost:6379/0
        run: pytest -q -rs
```

log จริง

```console
##[group]Starting redis service container
redis service is starting, waiting 2 seconds before checking again.
redis service is healthy.
...
10 passed in 0.23s
```

เทียบกับรอบที่ไม่ตั้ง `REDIS_URL` ใน job เดียวกัน

```console
SKIPPED [1] test_integration.py:12: ไม่ได้ตั้ง REDIS_URL
9 passed, 1 skipped in 0.69s
```

`-rs` สั่งให้พิมพ์เหตุผลที่ข้าม **ใส่ไว้เสมอใน CI** ไม่อย่างนั้นวันที่ตัวแปรหาย test จะถูกข้ามเงียบ ๆ แล้วขึ้นเขียวไปเป็นเดือน

### localhost หรือ redis

จุดที่คนติดมากที่สุด คำตอบขึ้นกับว่า **job รันอยู่ที่ไหน**

| job รันบน | ต่อด้วย | ต้องมี `ports` |
|---|---|---|
| runner โดยตรง (ปกติ) | `localhost:6379` | ต้องมี |
| container (ใช้ `container:`) | `redis:6379` | ไม่ต้อง |

ลองใช้ชื่อ `redis` จาก runner โดยตรง ผลจริง

```console
redis.exceptions.ConnectionError: Error -3 connecting to redis:6379. Temporary failure in name resolution.
```

ชื่อ `redis` มีอยู่ในเครือข่ายของ Docker เท่านั้น runner อยู่นอกวงนั้น เป็นเรื่องเดียวกับ [ตอน 4.4](../docker/4-network.md)

### ต้องรอให้พร้อม

`--health-cmd` ทำให้ GitHub รอจน Redis ตอบได้ก่อนเริ่ม step แรก ถ้าไม่ใส่ จะเริ่มทันทีที่ container เปิด ฐานข้อมูลที่เปิดช้าอย่าง PostgreSQL จะทำให้ test แรกพังเป็นบางครั้ง ซึ่งพาเราไปหัวข้อถัดไป

### service container หรือ Compose

ใช้ `docker compose up --wait` ใน step แทนก็ได้ และ job `image` ของเราทำแบบนั้น

| | Service container | Compose |
|---|---|---|
| รันในเครื่องเราได้เหมือนกัน | ไม่ | **ได้** |
| ต้องเขียนเพิ่ม | น้อย | มีไฟล์อยู่แล้ว |
| เหมาะกับ | test ที่ต้องการแค่ฐานข้อมูล | ทดสอบ image จริงทั้งชุด |

## 3. Flaky test

test ที่โค้ดเดิมแต่ผลไม่เหมือนเดิม ดูตัวอย่างที่เขียนกันบ่อย มีงานเบื้องหลังที่ใช้เวลา 20–60 มิลลิวินาที และ test รอ 50

```python
def test_waits_with_sleep():
    done = []

    def work():
        time.sleep(random.uniform(0.02, 0.06))
        done.append(1)

    threading.Thread(target=work).start()
    time.sleep(0.05)
    assert done == [1]
```

รัน 20 ครั้ง

```console
      6 fail      14 pass
```

พัง 30% แต่ถ้าคนเขียนรันสามครั้งแล้วผ่าน ก็คงส่งขึ้นมา เปลี่ยนจาก "รอเวลาคงที่" เป็น "รอจนเห็นผล"

```python
def wait_until(check, timeout=5):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if check():
            return True
        time.sleep(0.01)
    return False

# ใน test
    assert wait_until(lambda: done == [1])
```

```console
     20 pass
```

และเร็วขึ้นโดยเฉลี่ยด้วย เพราะไม่รอเกินจำเป็น

| สาเหตุ | สังเกตจาก | แก้ |
|---|---|---|
| รอเวลาคงที่ | มี `sleep` ใน test | รอจนเห็นผล แบบข้างบน |
| ขึ้นกับลำดับ | รันเดี่ยวผ่าน รันรวมพัง | แต่ละ test สร้างข้อมูลของตัวเอง |
| ใช้ของร่วมกัน | พังเมื่อรันขนาน | ชื่อ key หรือฐานข้อมูลแยกต่อ test |
| เวลาและวันที่ | พังตอนเที่ยงคืนหรือสิ้นเดือน | ส่งเวลาเข้าไปแทนการอ่านนาฬิกา |
| เรียกบริการข้างนอก | พังเมื่อเน็ตมีปัญหา | ใช้ของปลอม |
| service ยังไม่พร้อม | พังเฉพาะ test แรก | healthcheck |

**หาอย่างไร** รันซ้ำจนพัง `for i in $(seq 50); do pytest -q test_x.py || break; done`

**ระหว่างที่ยังแก้ไม่ได้** ทางเลือกที่พอรับได้คือแยก test ตัวนั้นออกไปรันต่างหากพร้อมเปิด issue และกำหนดวันแก้ ส่วนการตั้งให้ลองใหม่อัตโนมัติทุกตัวเป็นการซ่อนบั๊กจริงที่เกิดเป็นครั้งคราว ซึ่งผู้ใช้จะเจอแทน

## 4. เก็บรายงาน

log พันบรรทัดอ่านยาก ให้ pytest เขียนผลเป็นไฟล์มาตรฐานชื่อ JUnit XML แล้วเก็บเป็น artifact

```yaml
      - run: pytest -q -rs --junitxml=report.xml
      - if: ${{ !cancelled() }}
        uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          name: test-report
          path: report.xml
          retention-days: 7
```

**`if: ${{ !cancelled() }}` ขาดไม่ได้** ถ้าไม่ใส่ รายงานจะถูกเก็บเฉพาะตอนที่ผ่าน ซึ่งเป็นตอนที่ไม่มีใครต้องการมัน

GitHub ไม่มีหน้าแสดงผล JUnit ในตัว ต้องเขียนสรุปลง `$GITHUB_STEP_SUMMARY` เอง ส่วน GitLab และ Jenkins แสดงให้ (ตอน 5.9 และ 5.11)

### Coverage

coverage บอกว่า test **วิ่งผ่าน** โค้ดกี่เปอร์เซ็นต์ ไม่ได้บอกว่าตรวจอะไร test ที่ไม่มี `assert` เลยก็ได้ 100% ใช้หาส่วนที่ไม่มีใครทดสอบ อย่าตั้งเป็นเป้าหมาย เพราะคนจะเขียน test เพื่อเพิ่มตัวเลข

## 5. ไม่ผ่านคือ merge ไม่ได้

pipeline แดงแต่กด merge ได้ คือคำแนะนำ ไม่ใช่ด่าน ใน repo ของตัวเองไปที่ **Settings → Rules → Rulesets → New branch ruleset**

1. ตั้งชื่อ และ **Enforcement status** เป็น Active
2. **Target branches** เลือก default branch
3. เปิด **Require a pull request before merging**
4. เปิด **Require status checks to pass** แล้วเพิ่มชื่อ job `test` และ `image`
5. เปิด **Block force pushes**

repo ส่วนตัวต้องใช้แผนเสียเงินจึงจะตั้ง ruleset ได้ ส่วน repo สาธารณะใช้ได้ฟรี

GitHub เก็บ check ด้วย **ชื่อ job** เปลี่ยนชื่อ job แล้วลืมแก้กฎ PR จะค้างรอชื่อเดิมตลอดไป

### กับดักของ check ที่บังคับ

| สถานการณ์ | ผลที่ได้ | ทำอย่างไร |
|---|---|---|
| ทั้ง workflow ถูกข้ามเพราะ `paths` ไม่ตรง | ค้าง **Pending** merge ไม่ได้ | เอา `paths` ออกจาก workflow ที่บังคับ |
| job ถูกข้ามเพราะ `if` เป็นเท็จ | นับว่า **ผ่าน** | ระวัง job ที่ไม่ได้ตรวจอะไรแต่ขึ้นเขียว |
| ใช้ merge queue แต่ workflow ไม่มี event `merge_group` | ค้างรอ | เพิ่ม `merge_group:` ใน `on` |

สองแถวแรกตรงข้ามกันและทำให้งงมาก ทางออกที่ใช้กันเมื่อมีหลาย job คือมี job สรุปหนึ่งตัวแล้วบังคับแค่ตัวนั้น

```yaml
  all-green:
    if: ${{ always() }}
    needs: [test, image]
    runs-on: ubuntu-latest
    steps:
      - env:
          FAILED: ${{ contains(needs.*.result, 'failure') || contains(needs.*.result, 'cancelled') || contains(needs.*.result, 'skipped') }}
        run: test "$FAILED" = false
```

ต้องมี `always()` เพราะถ้า `test` พัง job นี้จะถูกข้าม แล้ว "ข้าม" นับว่าผ่าน

**Merge queue** ใช้เมื่อทีมใหญ่จน PR สองอันที่ต่างก็ผ่าน รวมกันแล้วพัง มันเอา PR มาเรียงคิวแล้วทดสอบผลรวมทีละอันก่อนเข้า `main` ทีมเล็กยังไม่ต้องใช้

## 6. สิ่งที่ทดสอบแล้วและยังไม่ได้ทดสอบ

service container, การข้าม test, ชื่อ `redis` ที่ใช้ไม่ได้ และ flaky test รันจริงทั้งหมด ส่วน ruleset, `all-green` และ merge queue เขียนตามเอกสาร เพราะต้องแก้การตั้งค่า repo ซึ่งเป็นสิทธิ์ของเจ้าของ

## แบบฝึก

1. เปิด Redis ในเครื่องแล้วรัน integration test เอง

   ```bash
   docker run --rm -d --name test-redis -p 127.0.0.1:6379:6379 redis:8-alpine
   REDIS_URL=redis://127.0.0.1:6379/0 pytest -q -rs
   docker stop test-redis
   ```

2. เขียน integration test อีกหนึ่งข้อ: สร้างสองลิงก์ ต้องได้ `id` ไม่ซ้ำกัน
3. เก็บรายงานด้วยสองแบบ มีและไม่มี `!cancelled()` แล้วทำ test ให้พัง ดูว่าแบบไหนได้ไฟล์
4. ตั้ง ruleset แล้วยืนยันว่า PR ที่แดง merge ไม่ได้
5. **ทำให้พัง:** คัดลอก test ที่มี `sleep` ไปรัน 20 ครั้ง นับผล แล้วแก้จนผ่าน 20 ครั้ง
6. **ทำให้พัง:** ลบ `ports` ออกจาก service container แล้วอ่าน error เทียบกับกรณีใช้ชื่อ `redis`
7. **โจทย์ซ่อม:** ทีมตั้ง check `test` เป็นบังคับ PR ที่แก้แค่ `README.md` ค้างทุกอัน หาสาเหตุและทางแก้สองแบบ

<details><summary>แนวตอบข้อ 6 และ 7</summary>

ข้อ 6: ได้ `Connection refused` เพราะชื่อ `localhost` มีอยู่จริงแต่ไม่มีใครฟังที่ port นั้น ต่างจากชื่อ `redis` ที่หาไม่เจอตั้งแต่แรก แยกสองแบบนี้ออกได้ก็รู้แล้วว่าต้องไปแก้ตรงไหน

ข้อ 7: workflow มี `paths` จึงไม่เริ่ม check จึงไม่มีวันมา แก้โดยเอา `paths` ออก หรือให้ workflow เริ่มเสมอแล้วใช้ `if` ที่ระดับ job ซึ่งข้ามแล้วนับว่าผ่าน
</details>

## เช็กความเข้าใจ

1. ทำไม integration test ต่อด้วย `localhost` ไม่ใช่ `redis`
2. test ผ่าน 9 ข้าม 1 ควรเชื่อไหม
3. ทำไมไม่ตั้งให้รัน test ที่พังซ้ำสามครั้งอัตโนมัติ
4. job ที่บังคับถูกข้ามเพราะ `if` เป็นเท็จ PR จะ merge ได้ไหม
5. coverage 100% แปลว่าไม่มีบั๊กใช่ไหม

<details><summary>เฉลย</summary>

1. step รันบน runner ซึ่งอยู่นอกเครือข่ายของ Docker จึงเข้าผ่าน port ที่เปิดไว้
2. ต้องรู้ก่อนว่าข้ามเพราะอะไร ใช้ `-rs` ถ้าอยู่ใน job ที่ควรมี Redis แปลว่าตั้งค่าผิด
3. บั๊กที่เกิดเป็นครั้งคราวจะถูกซ่อนไว้ แล้วไปเกิดกับผู้ใช้
4. ได้ เพราะการข้ามนับว่าผ่าน
5. ไม่ บอกแค่ว่าโค้ดถูกรันผ่าน ไม่ได้บอกว่าตรวจผลหรือเปล่า
</details>

## อ่านต่อ

- [Redis service containers](https://docs.github.com/en/actions/tutorials/use-containerized-services/create-redis-service-containers)
- [Available rules for rulesets](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets)
- [Troubleshooting required status checks](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks)

[← 5.3](3-actions.md) · [ถัดไป: 5.5 สร้างและเผยแพร่ image →](5-build-publish.md)
