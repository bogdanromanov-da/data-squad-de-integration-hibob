@Library('printify')_

pipeline {
  agent {
    label 'master'
  }
  parameters {
    choice choices: ['upgrade', 'uninstall'], description: 'Upgrade: helm upgrade, Uninstall: helm uninstall', name: 'HELM_ACTION'
  }
  options {
    disableConcurrentBuilds()
    buildDiscarder(logRotator(numToKeepStr: '20'))
  }
  environment {
    // TODO: Set these parameters
    DEPLOYMENT_ENV = // TODO: Set Environment: prod, tech, merch
    DEPLOYMENT_NAMESPACE = "${env.DEPLOYMENT_ENV == 'tech' ? 'data-platform-shared' : 'data-platform'}"
    DEPLOYMENT_TYPE = "cronjob"
    DEPLOYMENT_NAME = // TODO: Set Deployment name
    ECR_REPO_NAME = "data-squad-de-$DEPLOYMENT_NAME"
    KUBE_CONFIG_FILE = "${env.DEPLOYMENT_ENV == 'prod' ? 'ProdClusterDataPlatformKubeConfig' : (env.DEPLOYMENT_ENV == 'tech' ? 'SharedServicesClusterDataPlatformKubeConfig' : 'NonProdClusterDataPlatformKubeConfig')}"

    GIT_COMMIT_SHORT = sh(script: "printf \$(git rev-parse --short ${GIT_COMMIT})", returnStdout: true)
    IMG_TAG = "${BUILD_NUMBER}-${GIT_COMMIT_SHORT}"
    TRIGGERED_BY = "${currentBuild.getBuildCauses()[0].shortDescription}"
  }
  stages {
    stage("Build") {
      when {
        expression { return params.HELM_ACTION == 'upgrade' }
      }
      agent {
        label 'kaniko'
      }
      steps {
        container('kaniko') {
          withCredentials([
              [
                $class: 'AmazonWebServicesCredentialsBinding',
                credentialsId: "data_ecr",
                accessKeyVariable: 'AWS_ACCESS_KEY_ID',
                secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'
              ],
              string(credentialsId: 'data-squad-libs', variable: 'GITHUB_TOKEN')
            ]) {
            sh """
                /kaniko/executor \
                    --cache=true \
                    --cache-copy-layers \
                    --compressed-caching=false \
                    --snapshotMode=redo \
                    --context=`pwd` \
                    --build-arg GITHUB_TOKEN \
                    --destination=611854859268.dkr.ecr.us-east-2.amazonaws.com/${ECR_REPO_NAME}:latest \
                    --destination=611854859268.dkr.ecr.us-east-2.amazonaws.com/${ECR_REPO_NAME}:v-${IMG_TAG}
                """
          }
        }
//        container('aws-cli') {
//          getECRScannerResults(env.ECR_REPO_NAME, "v-${IMG_TAG}")
//        }
      }
    }
    stage("Upgrade") {
      when {
        expression { return params.HELM_ACTION == 'upgrade' }
      }
      agent {
        kubernetes {
          label 'deployment'
          defaultContainer 'deployment'
        }
      }
      steps {
        script {
          container('deployment') {
            milestone 1
            timeout(time: 15, unit: 'MINUTES') {
              slackSend channel: "data-squad-builds",
                        color: "warning",
                        message: "New version of `${JOB_NAME}` ready to be upgraded to [${DEPLOYMENT_ENV}] [${DEPLOYMENT_NAMESPACE}]. :face_with_monocle: Promote here: ${BUILD_URL}\n${TRIGGERED_BY}"
              input "Upgrade [${DEPLOYMENT_ENV}] [${DEPLOYMENT_NAMESPACE}]?"
            }
            milestone 2
            slackSend channel: "data-squad-builds",
                      color: "warning",
                      message: "New version of `${JOB_NAME}` promoted. :white_check_mark:"
            dir('helm') {
              withCredentials([[$class: 'AmazonWebServicesCredentialsBinding', accessKeyVariable: 'AWS_ACCESS_KEY_ID', credentialsId: 'jenkins-tech', secretKeyVariable: 'AWS_SECRET_ACCESS_KEY']]) {
                sh "sops -d -i values-${DEPLOYMENT_ENV}-secrets.yaml"
              }
              withCredentials([
                [$class: 'AmazonWebServicesCredentialsBinding', accessKeyVariable: 'AWS_ACCESS_KEY_ID', credentialsId: "jenkins-${DEPLOYMENT_ENV}", secretKeyVariable: 'AWS_SECRET_ACCESS_KEY'],
                string(credentialsId: 'data-squad-libs', variable: 'GITHUB_TOKEN')
              ]) {
                def HELM_TEMPLATE_VERSION = sh(script: "cat values-${DEPLOYMENT_ENV}.yaml | grep version | sed 's/^version: //'", returnStdout: true).trim()
                sh """
                set +x
                helm repo add data-squad-de "https://oauth2:$GITHUB_TOKEN@raw.githubusercontent.com/printify/data-squad-de-helm/main/"
                helm repo update
                helm upgrade                                        \
                  --install                                         \
                  --set image.tag=v-${IMG_TAG}                      \
                  --namespace ${DEPLOYMENT_NAMESPACE} --wait        \
                  --kubeconfig ~/.kube/${KUBE_CONFIG_FILE}          \
                  -f values-${DEPLOYMENT_ENV}.yaml                  \
                  -f values-${DEPLOYMENT_ENV}-secrets.yaml          \
                  --version "$HELM_TEMPLATE_VERSION"                \
                  ${DEPLOYMENT_NAME} data-squad-de/de-generic-${DEPLOYMENT_TYPE}
                """
              }
            }
          }
        }
      }
    }
    stage ("Uninstall") {
      when {
        expression { return params.HELM_ACTION == 'uninstall' }
      }
      agent {
        label 'deployment'
      }
      steps {
        container('deployment') {
          dir('helm') {
            withCredentials([[$class: 'AmazonWebServicesCredentialsBinding', accessKeyVariable: 'AWS_ACCESS_KEY_ID', credentialsId: "jenkins-${DEPLOYMENT_ENV}", secretKeyVariable: 'AWS_SECRET_ACCESS_KEY']]) {
              sh """
              helm uninstall                                    \
                --namespace ${DEPLOYMENT_NAMESPACE}             \
                --kubeconfig ~/.kube/${KUBE_CONFIG_FILE}        \
                ${DEPLOYMENT_NAME}
              """
            }
          }
        }
      }
    }
  }
  post {
    success {
      slackSend channel: "data-squad-builds",
                color: "good",
                message: "`${JOB_NAME}` $HELM_ACTION [${DEPLOYMENT_ENV}] [${DEPLOYMENT_NAMESPACE}]\n${TRIGGERED_BY}"
    }
    failure {
      slackSend channel: "data-squad-builds",
                color: "danger",
                message: "`${JOB_NAME}` $HELM_ACTION [${DEPLOYMENT_ENV}] [${DEPLOYMENT_NAMESPACE}] build has failed :boom:, please, check: ${BUILD_URL}\n${TRIGGERED_BY}"
    }
  }
}
