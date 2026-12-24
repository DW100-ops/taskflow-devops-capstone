terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

resource "docker_image" "taskflow" {
  name = "taskflow:v1"
  build {
    context = ".."
    tag     = ["taskflow:v1"]
  }
}

resource "docker_container" "taskflow" {
  name  = "taskflow-terraform"
  image = docker_image.taskflow.image_id
  ports {
    internal = 5000
    external = 5001
  }
}
