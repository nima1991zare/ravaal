allprojects {
    repositories {
        // The Flutter artifact mirror (download.flutter.io) answers 403 rather
        // than 404 for anything it does not host, which aborts resolution
        // instead of falling through to the next repository. Bind androidx to
        // Google's Maven so that mirror is never consulted for it.
        exclusiveContent {
            forRepository { google() }
            filter { includeGroupByRegex("androidx\\..*") }
        }
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
