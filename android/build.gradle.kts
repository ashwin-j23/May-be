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

fun Project.configureNamespaceIfMissing() {
    val androidExtension = extensions.findByName("android")
    if (androidExtension is com.android.build.gradle.BaseExtension) {
        if (androidExtension.namespace == null) {
            androidExtension.namespace = if (name == "isar_flutter_libs") {
                "dev.isar.isar_flutter_libs"
            } else {
                group.toString()
            }
        }
    }
}

fun Project.configureCompileSdkIfLower() {
    val androidExtension = extensions.findByName("android")
    if (androidExtension is com.android.build.gradle.BaseExtension) {
        val current = androidExtension.compileSdkVersion
            ?.removePrefix("android-")
            ?.toIntOrNull()
        if (current == null || current < 36) {
            androidExtension.compileSdkVersion("android-36")
        }
    }
}

subprojects {
    // Some subprojects may already be evaluated by the time this runs
    // (evaluationDependsOn(":app") above forces early evaluation order),
    // so calling afterEvaluate on them here throws "Cannot run
    // Project.afterEvaluate(Action) when the project is already evaluated."
    // Configure immediately for those, and only defer via afterEvaluate
    // for subprojects that have not evaluated yet.
    if (state.executed) {
        configureNamespaceIfMissing()
        configureCompileSdkIfLower()
    } else {
        afterEvaluate {
            configureNamespaceIfMissing()
            configureCompileSdkIfLower()
        }
    }
}
