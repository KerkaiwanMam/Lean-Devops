// เรียกใน Jenkinsfile ว่า  buildInfo 'demo'
def call(String name) {
  withEnv(["APP_NAME=${name}"]) {
    sh 'echo "$APP_NAME build $BUILD_NUMBER commit $(git rev-parse --short HEAD)"'
  }
}
