buildscript {
    repositories {
        google()
        mavenCentral()
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir = newBuildDir.dir(name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

afterEvaluate {
    subprojects.forEach { project ->
        val androidExtension = project.extensions.findByName("android")
        if (androidExtension != null) {
            val android = androidExtension as org.gradle.api.plugins.ExtensionAware
            val extensions = android.extensions
            val namespaceProperty = extensions.extraProperties.properties["namespace"]
            if (namespaceProperty == null) {
                extensions.extraProperties.set("namespace", project.group.toString())
            }
            if (project.name == "isar_flutter_libs") {
                extensions.extraProperties.set("namespace", "dev.isar.isar_flutter_libs")
            }
        }
    }
}
