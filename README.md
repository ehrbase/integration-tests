# EHRbase Integration Tests with Robot Framework

## Running Robot tests outside of Docker

<details>
<summary><b>Prerequisites</b></summary>
<br>

1. **Docker installed**
    * [Get Docker](https://docs.docker.com/get-started/get-docker/)
2. **Python 3.11.x & Pip installed:**
    * [Python Downloads](https://www.python.org/downloads/)
    * [Pip Installation Guide](https://pip.pypa.io/en/stable/installation/)
3. **Robot Framework & dependencies installed:**
    * Run the following command inside your `.\integration-tests\tests` folder path:
      ```bash
      pip install -r requirements.txt
      ```
4. **An EHRbase instance running on port `8080`:**
   <details>
   <summary><i>Click to expand: Configure & run EHRbase instance</i></summary>
   <br>

    1. Create the Docker network:
       ```bash
       docker network create ehrbase-net
       ```
    2. Spin up the Postgres database:
       ```bash
       docker run --name ehrdb --network ehrbase-net -e POSTGRES_PASSWORD=postgres -d -p 5432:5432 ehrbase/ehrbase-v2-postgres:16.2
       ```
    3. Get EHRBase repository locally from https://github.com/ehrbase/ehrbase 
    4. Change the following properties in `ehrbase/configuration/src/main/resources/application.yml`:
        ```yaml
        ehrscape.enabled: true
        tags.enabled: true
        aql.debugging-enabled: true
        aql.response.generator-details-enabled: true
        ```
       > **Note:** If you need to modify other settings, feel free to do so. However, please note that existing Robot tests are tightly coupled to the default configuration and may fail if other values are changed.

    5. Build the project (run from the root `/ehrbase` folder):
       ```bash
       mvn clean install -Dmaven.test.skip=true
       ```
    6. Start the application (run from the root `/ehrbase` folder):
       ```bash
       java -jar application/target/ehrbase.jar --server.nodename=local.ehrbase.org
       ```
    7. Wait for the confirmation message in your console:  
       `Started EhrBase in X seconds`
   </details>
</details>

From `.\integration-tests` root project directory, run:
```bash
cd tests
.\run_local_tests.sh
```
Results will be stored in `.\integration-tests\results\test-suites`

---
## Running Robot tests in Docker

<details>
<summary><b>Prerequisites</b></summary>
<br>

1. Get EHRBase repository locally from https://github.com/ehrbase/ehrbase (if not present)
2. Change the following properties in `.\ehrbase\configuration\src\main\resources\application.yml`:
    ```yaml
    ehrscape.enabled: true
    tags.enabled: true
    aql.debugging-enabled: true
    aql.response.generator-details-enabled: true
    ```
    > **Note:** If you need to modify other settings, feel free to do so. However, please note that existing Robot tests are tightly coupled to the default configuration and may fail if other values are changed.
2. Build the project (run from the root `.\ehrbase` folder):
   ```bash
   mvn clean install -Dmaven.test.skip=true
   ```
3. Build Docker image (run from the root `.\ehrbase` folder):
   ```bash
   docker build -t ehrbase/ehrbase:next .
   ```
4. Set environment variable `EHRBASE_IMAGE`:
   ```bash
   SET EHRBASE_IMAGE=ehrbase/ehrbase:next
   ```
</details>

Execute a single test suite (run from the root `.\ehrbase` folder).
* Results will be stored in `.\ehrbase\tests\results\(folder_with_test_suite_path_name)`.
* Example:
  - .\ehrbase\tests\results\SANITY
  - .\ehrbase\tests\results\STORED_QUERY
<details>
<summary><b>Expand commands to run tests in Docker</b></summary>
<br>

```bash
docker compose -f docker-compose.yml -f tests/docker-compose-int-test.yml run \
  --remove-orphans --rm ehrbase-integration-tests runRobotTest \
  --serverBase http://ehrbase:8080 \
  --name SANITY \
  --path SANITY \
  --tags Sanity \
  --env NONE
```
For the other suites, just replace below lines (for example) in the above full command:
```bash
...
  --name STORED_QUERY \
  --path STORED_QUERY \
  --tags stored_query \
...
```
```bash
...
  --name COMPOSITION \
  --path COMPOSITION \
  --tags COMPOSITION \
...
```
```bash
...
  --name CONTRIBUTION \
  --path CONTRIBUTION \
  --tags CONTRIBUTION \
...
```
```bash
...
  --name DIRECTORY \
  --path DIRECTORY \
  --tags DIRECTORY \
...
```
```bash
...
  --name AQL \
  --path AQL \
  --tags AQL_TESTS_PACKAGE \
...
```
```bash
...
  --name EHR_SERVICE \
  --path EHR_SERVICE \
  --tags EHR_SERVICE \
...
```
```bash
...
  --name EHR_STATUS \
  --path EHR_STATUS \
  --tags EHR_STATUS \
...
```
```bash
...
  --name EHRSCAPE \
  --path EHRSCAPE \
  --tags EhrScapeTag \
...
```
```bash
...
  --name TAGS \
  --path TAGS \
  --tags TAGS_SUITES \
...
```
```bash
...
  --name TEMPLATE \
  --path TEMPLATE \
  --tags template \
...
```
```bash
...
  --name SWAGGER \
  --path SWAGGER \
  --tags SWAGGER_EHRBASE \
...
```
</details>


## Reading results
For both options, log.html and output.xml files will be created where:
1. **output.xml** - generated during test execution. After test execution is completed, it will be automatically post-processed by [Rebot](https://robot-framework.readthedocs.io/en/stable/_modules/robot/rebot.html) tool, which is an integral part of Robot Framework, generating the user-friendly **log.html** file.
2. **log.html** - contains details about the executed test cases in HTML format. Test suite, test case and keyword details have a hierarchical structure for better readability.

References:
- [output.xml](https://robotframework.org/robotframework/latest/RobotFrameworkUserGuide.html#output-file)
- [log.html](https://robotframework.org/robotframework/latest/RobotFrameworkUserGuide.html#log-file)

## Docker images

Images are published to Docker Hub as [ehrbase/integration-tests](https://hub.docker.com/r/ehrbase/integration-tests/tags).

| Branch      | Tag                                         | Workflow                                                 |
|-------------|---------------------------------------------|----------------------------------------------------------|
| `main`      | `latest`                                    | [build.yml](.github/workflows/build.yml)                 |
| `feature/*` | branch name with `/` replaced by `-`        | [build-feature.yml](.github/workflows/build-feature.yml) |

### Feature branch images

**Created:** every push to a branch named `feature/<name>` builds a multi-arch image (`linux/amd64`, `linux/arm64`) and pushes it. The build can also be started by hand from the Actions tab ("Build and push", then pick the branch). Branches with another prefix, and branches in forks, do not get an image.

**Tag name:** the full branch name, where every run of characters other than letters, digits, `.`, `_` and `-` becomes a single `-`. Case is kept.

| Branch                              | Image                                                        |
|-------------------------------------|--------------------------------------------------------------|
| `feature/CDR-2195`                  | `ehrbase/integration-tests:feature-CDR-2195`                 |
| `feature/CDR-1460_fix_robot_suites` | `ehrbase/integration-tests:feature-CDR-1460_fix_robot_suites` |

To run the tests with a feature image, set `EHRBASE_INTEGRATION_TEST_IMAGE` to it before starting the compose setup of EHRbase.

**Removed:** [cleanup-feature-image.yml](.github/workflows/cleanup-feature-image.yml) deletes the tag from Docker Hub when

- the pull request of the branch is merged or closed without merging, or
- the branch is deleted, with or without a pull request.

If the tag no longer exists, the cleanup does nothing. A closed pull request that is reopened has no image until the next push to the branch or a manual run of the build. The `latest` tag is never removed.
