buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        // Add this line (use the latest stable version as of now)
        classpath 'com.google.gms:google-services:4.4.4'
        
        // If you're also using the Android Gradle Plugin (AGP), it should already be here or added similarly, e.g.:
        // classpath 'com.android.tools.build:gradle:8.9.0'  // ← example, adjust to your version
    }
}

// Your existing content remains below
allprojects {
    repositories {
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