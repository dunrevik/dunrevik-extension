# 확정 도구와 미결 사항

## 확정 도구

2026-10-14 확정. 서버 스택 재검토 관문에서 Spring Boot로 전환하면 서버 쪽 항목은 다시 정함.

- 런타임은 Node.js 22.12 이상. Vitest 5가 요구하는 하한
- DB는 PostgreSQL 17. 버전은 한 곳의 설정 상수에서만 정의하고 테스트 이미지와 개발 DB가 같은 값을 씀. 배포 환경이 정해지면 사용자가 다시 맞춤
- DB 접근은 `pg`(node-postgres)와 SQL 직접 작성. 사용은 infrastructure의 저장소 클래스에 한정하고 ORM과 쿼리 빌더를 도입하지 않음
- 마이그레이션은 node-pg-migrate의 SQL 파일 형식. 테스트 준비 단계에서는 `runner()`로 프로그램 호출
- 테스트 러너는 서버와 웹 모두 Vitest. 웹은 1차에 순수 로직만 검증하며 DOM 환경, Testing Library, E2E 도구는 처음 필요해질 때 멈추고 물을 것
- 웹 빌드는 Vite, React, TypeScript(`react-ts` 템플릿)
- 테스트용 PostgreSQL은 Testcontainers(`@testcontainers/postgresql`). 실행당 컨테이너 하나를 globalSetup에서 띄우고 테스트 파일마다 별도 DB를 만듦. DB mock, PGlite, 인메모리 에뮬레이터를 쓰지 않음
- 개발 머신에 Docker 28.5.1이 설치되어 있음. 확인일 2026-10-14
- 확인하지 못한 것은 Vitest의 파일 병렬 실행과 globalSetup의 동작과 기본값, node-pg-migrate의 지원 Node·PostgreSQL 버전, 템플릿 DB 복제 방식. 해당 지점에서 실행으로 확인하고 보고함

## 미결 사항

아래는 구현하지 않음. 해당 지점에 닿으면 멈추고 보고함.

- 위반 심각도 구분 여부. 필드를 두지 않음
- `applied`에 결과 필드를 둘지. 두 번째 `schema_version`이 생길 때 결정하며 그때까지 필드를 두지 않음
- 규격 수립 보조의 안내 항목. 웹 규격 편집 화면 설계 때 재검토하며 그 전에는 구현하지 않음
- 위반 맵 생성 비용. 위치 층은 지정된 셀만 계산하는 구조로 구현하고, 모든 셀의 맵을 보관하거나 측정 전에 최적화하지 않음
- 서버 스택. Node.js/TypeScript 유지와 Spring Boot 전환 중 단계 3 착수 전 관문에서 판단함
