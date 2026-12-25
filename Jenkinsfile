// Build, test, tag and push the image, then record the new tag in gitops/.
// ArgoCD sees that commit and deploys it. Jenkins has no access to the cluster.
pipeline {
    agent any

    options {
        disableConcurrentBuilds()
        timestamps()
        timeout(time: 45, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '15'))
    }

    triggers {
        githubPush()               // the webhook, immediate
        pollSCM('H/5 * * * *')     // safety net if a webhook gets lost
    }

    environment {
        // DOCKERHUB_USER comes from the Jenkins settings (jenkins/casc.yaml)
        IMAGE = "docker.io/${env.DOCKERHUB_USER}/vprofile-app"
        DOCKER_BUILDKIT = '1'
    }

    stages {
        stage('Check changes') {
            steps {
                script {
                    def manual = !currentBuild.getBuildCauses('hudson.model.Cause$UserIdCause').isEmpty()
                    def last = env.GIT_PREVIOUS_SUCCESSFUL_COMMIT ?: ''
                    def changed = sh(returnStatus: true, script: "bash ci/needs-build.sh ${last}") == 0
                    env.BUILD_IMAGE = (manual || changed).toString()
                    env.TAG = "jenkins-${env.BUILD_NUMBER}-${env.GIT_COMMIT.take(7)}"
                    env.DEPLOYER = readFile('ci/deployer').trim()
                    currentBuild.displayName = env.BUILD_IMAGE == 'true' ? env.TAG : "#${env.BUILD_NUMBER} (nothing to build)"
                }
            }
        }

        stage('Test') {
            when { environment name: 'BUILD_IMAGE', value: 'true' }
            steps {
                sh '''
                    rm -rf reports
                    docker build --progress=plain --target test-reports --output type=local,dest=reports app
                    # With cached layers the reports keep their old date, and Jenkins refuses old reports
                    touch reports/*.xml
                '''
                junit 'reports/*.xml'
            }
        }

        stage('Build image') {
            when { environment name: 'BUILD_IMAGE', value: 'true' }
            steps {
                sh 'docker build --progress=plain --build-arg APP_VERSION="$TAG" --tag "$IMAGE:$TAG" app'
            }
        }

        stage('Push image') {
            when { environment name: 'BUILD_IMAGE', value: 'true' }
            steps {
                withCredentials([usernamePassword(credentialsId: 'dockerhub', usernameVariable: 'REG_USER', passwordVariable: 'REG_TOKEN')]) {
                    // The login is kept in a temporary folder and removed afterwards
                    sh '''
                        export DOCKER_CONFIG="$(mktemp -d)"
                        trap 'rm -rf "$DOCKER_CONFIG"' EXIT
                        echo "$REG_TOKEN" | docker login --username "$REG_USER" --password-stdin
                        docker push "$IMAGE:$TAG"
                    '''
                }
            }
        }

        stage('Update GitOps') {
            when {
                environment name: 'BUILD_IMAGE', value: 'true'
                environment name: 'DEPLOYER', value: 'jenkins'
            }
            steps {
                withCredentials([gitUsernamePassword(credentialsId: 'github', gitToolName: 'Default')]) {
                    sh 'CI_NAME=Jenkins bash ci/update-manifest.sh "$IMAGE" "$TAG"'
                }
            }
        }
    }

    post {
        always {
            // The image is in the registry; the VM disk is small
            sh 'docker image rm "$IMAGE:$TAG" >/dev/null 2>&1 || true'
            cleanWs()
        }
    }
}
