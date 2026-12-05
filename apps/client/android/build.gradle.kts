import com.android.build.api.dsl.ApplicationExtension
import com.android.build.api.variant.LibraryAndroidComponentsExtension

allprojects {
    repositories {
        google()
        if (System.getenv("GITHUB_ACTIONS") == "true") {
            // Maven Central has rate-limited the release annotation tooling on
            // hosted runners. Prefer its Google Cloud mirror for Android Lint.
            maven {
                name = "MavenCentralLintMirror"
                url = uri("https://maven-central.storage-download.googleapis.com/maven2/")
                content {
                    onlyForConfigurations("androidLintTool")
                }
            }
        }
        mavenCentral()
    }
}

// LiteRT-LM, the on-device runtime, is reached by two modules: the chat
// plugin (flutter_litert_lm, which declares 0.10.0) for the assistant's
// models, and the app itself (NexEmbedder.kt) for the search model, whose
// EmbeddingEngine arrived in 0.18.0. One version for both, and forced onto
// every module rather than only resolved at packaging: a plugin compiled
// against 0.10.0 and run against 0.18.0 calls constructors by their 0.10.0
// shape, which fails at runtime and nowhere earlier. Compiled against the
// same version it runs with, any break is a build error in CI instead.
val litertlmVersion = "0.18.0"
extra["litertlmVersion"] = litertlmVersion
subprojects {
    configurations.configureEach {
        resolutionStrategy.eachDependency {
            if (requested.group == "com.google.ai.edge.litertlm") {
                useVersion(litertlmVersion)
                because("one LiteRT-LM for the chat plugin and the search model")
            }
        }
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

// Flutter plugin packages ship their own Gradle scripts, and some of them —
// audio_session 0.2.4, reached through just_audio — configure the Kotlin
// compiler with a bare `kotlin { }` block without applying the Kotlin plugin
// themselves:
//
//   Build file '.../audio_session-0.2.4/android/build.gradle.kts' line: 73
//   Extension of type 'KotlinAndroidProjectExtension' does not exist.
//
// They relied on something else having applied it for them, which no longer
// happens under Gradle 9 / AGP 9. Applying it to every Android subproject
// restores the extension those scripts expect. The plugin is already on the
// classpath — settings.gradle.kts declares it — so this only applies it, it
// does not add a dependency.
subprojects {
    plugins.withId("com.android.library") {
        plugins.apply("org.jetbrains.kotlin.android")
        if (name == "super_keyboard") {
            // The plugin pins SDK 34 and Java 8. It needs the app's compile
            // SDK for release dependencies and Java 17 to match Kotlin.
            val appAndroid = project(":app").extensions.getByType<ApplicationExtension>()
            extensions.getByType<LibraryAndroidComponentsExtension>().finalizeDsl { android ->
                android.compileSdk = appAndroid.compileSdk
                android.compileOptions.sourceCompatibility = JavaVersion.VERSION_17
                android.compileOptions.targetCompatibility = JavaVersion.VERSION_17
            }
        }
    }
}

// Not every plugin package pins a JVM target for its Kotlin sources, so the
// Kotlin compiler falls back to the JDK Gradle itself is running on — 21 here,
// because Android Lint needs 21 — while AGP compiles that same module's Java at
// 17. Gradle refuses the mismatch:
//
//   Execution failed for task ':file_picker:compileReleaseKotlin'
//   Inconsistent JVM-target compatibility detected for tasks
//   'compileReleaseJavaWithJavac' (17) and 'compileReleaseKotlin' (21).
//
// The app's own bytecode target is 17 and is not moving, so every subproject is
// held to the same number instead of inheriting whichever JDK happens to be
// running the build. Lazy on purpose: these tasks are registered later, when
// each plugin's own script is evaluated.
subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        compilerOptions.jvmTarget.set(
            org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17,
        )
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
