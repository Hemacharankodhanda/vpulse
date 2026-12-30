package com.vitap.pulse.vitap_pulse

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import com.vitap.pulse.vitap_pulse.feature.academics.AcademicsScreen
import com.vitap.pulse.vitap_pulse.feature.attendance.AttendanceScreen
import com.vitap.pulse.vitap_pulse.feature.auth.LoginScreen
import com.vitap.pulse.vitap_pulse.feature.auth.OtpPromptOverlay
import com.vitap.pulse.vitap_pulse.feature.auth.SemesterSelectionScreen
import com.vitap.pulse.vitap_pulse.feature.auth.WebVerifyOverlay
import com.vitap.pulse.vitap_pulse.feature.campus.CampusServiceDetailScreen
import com.vitap.pulse.vitap_pulse.feature.campus.CampusServiceType
import com.vitap.pulse.vitap_pulse.feature.campus.ServicesScreen
import com.vitap.pulse.vitap_pulse.feature.course_page.CoursePageScreen
import com.vitap.pulse.vitap_pulse.feature.downloads.DownloadsScreen
import com.vitap.pulse.vitap_pulse.feature.profile.AppearanceScreen
import com.vitap.pulse.vitap_pulse.feature.profile.ProfileScreen
import com.vitap.pulse.vitap_pulse.feature.timetable.TimetableScreen
import com.vitap.pulse.vitap_pulse.ui.navigation.PulseShell
import com.vitap.pulse.vitap_pulse.ui.navigation.PulseTab
import com.vitap.pulse.vitap_pulse.ui.theme.VitapPulseTheme
import kotlinx.coroutines.launch

private sealed interface AppDestination {
    data object Shell : AppDestination
    data object Profile : AppDestination
    data object Appearance : AppDestination
    data object SemesterPicker : AppDestination
    data object CoursePage : AppDestination
    data object Academics : AppDestination
    data object Downloads : AppDestination
    data class CampusService(val type: CampusServiceType) : AppDestination
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val repo = (application as VitapPulseApp).container.repository
        val initialTab = if (intent?.action == "com.vitap.pulse.ACTION_ATTENDANCE") {
            PulseTab.ATTENDANCE
        } else {
            PulseTab.TIMETABLE
        }

        setContent {
            val themeMode by repo.themeMode.collectAsState()
            val designStyle by repo.designStyle.collectAsState()
            val colorPalette by repo.colorPalette.collectAsState()
            val isLoggedIn by repo.isLoggedIn.collectAsState()
            val semesters by repo.semesters.collectAsState()
            val selectedSemester by repo.selectedSemester.collectAsState()
            val scope = rememberCoroutineScope()

            var selectedTab by remember { mutableStateOf(initialTab) }
            var destination by remember { mutableStateOf<AppDestination>(AppDestination.Shell) }

            LaunchedEffect(isLoggedIn, selectedSemester?.id) {
                if (isLoggedIn && selectedSemester != null) {
                    repo.refreshDashboard()
                }
            }

            VitapPulseTheme(
                themeMode = themeMode,
                designStyle = designStyle,
                colorPalette = colorPalette,
            ) {
                Surface(
                    color = MaterialTheme.colorScheme.background,
                    contentColor = MaterialTheme.colorScheme.onBackground,
                    modifier = Modifier.fillMaxSize(),
                ) {
                    Box(modifier = Modifier.fillMaxSize()) {
                when {
                    !isLoggedIn -> {
                        LoginScreen(
                            repo = repo,
                            onLoginSuccess = {
                                if (repo.selectedSemester.value == null && repo.semesters.value.isNotEmpty()) {
                                    destination = AppDestination.SemesterPicker
                                } else {
                                    destination = AppDestination.Shell
                                }
                            },
                        )
                    }
                    selectedSemester == null -> {
                        SemesterSelectionScreen(
                            semesters = semesters,
                            selectedSemester = selectedSemester,
                            onSelectSemester = { sem ->
                                scope.launch {
                                    repo.selectSemester(sem)
                                    destination = AppDestination.Shell
                                }
                            },
                        )
                    }
                    else -> {
                        if (destination != AppDestination.Shell) {
                            BackHandler { destination = AppDestination.Shell }
                        }
                        val reducedMotion = com.vitap.pulse.vitap_pulse.ui.theme.AppTheme.current.motion.reducedMotion
                        AnimatedContent(
                            targetState = destination,
                            transitionSpec = {
                                val dur = if (reducedMotion) 0 else 230
                                val exitDur = if (reducedMotion) 0 else 190
                                val enteringSub = targetState != AppDestination.Shell
                                if (enteringSub) {
                                    (slideInHorizontally(tween(dur)) { it / 6 } + fadeIn(tween(dur)))
                                        .togetherWith(slideOutHorizontally(tween(exitDur)) { -it / 10 } + fadeOut(tween(exitDur)))
                                } else {
                                    (slideInHorizontally(tween(dur)) { -it / 6 } + fadeIn(tween(dur)))
                                        .togetherWith(slideOutHorizontally(tween(exitDur)) { it / 6 } + fadeOut(tween(exitDur)))
                                }
                            },
                            label = "rootNavTransition",
                        ) { dest ->
                        when (dest) {
                            AppDestination.Shell -> PulseShell(
                                repo = repo,
                                selectedTab = selectedTab,
                                onSelectTab = { selectedTab = it },
                                timetableContent = {
                                    TimetableScreen(
                                        repo = repo,
                                        onOpenProfile = { destination = AppDestination.Profile },
                                        onOpenCoursePage = { destination = AppDestination.CoursePage },
                                    )
                                },
                                attendanceContent = {
                                    AttendanceScreen(repo = repo)
                                },
                                servicesContent = {
                                    ServicesScreen(
                                        repo = repo,
                                        onOpenAcademics = { destination = AppDestination.Academics },
                                        onOpenCoursePage = { destination = AppDestination.CoursePage },
                                        onOpenDownloads = { destination = AppDestination.Downloads },
                                        onOpenService = { type -> destination = AppDestination.CampusService(type) },
                                        onOpenProfile = { destination = AppDestination.Profile },
                                        onOpenAppearance = { destination = AppDestination.Appearance },
                                    )
                                },
                            )
                            AppDestination.Profile -> ProfileScreen(
                                repo = repo,
                                onBack = { destination = AppDestination.Shell },
                                onChangeSemester = { destination = AppDestination.SemesterPicker },
                                onSignedOut = { destination = AppDestination.Shell },
                            )
                            AppDestination.Appearance -> AppearanceScreen(
                                repo = repo,
                                onBack = { destination = AppDestination.Shell },
                            )
                            AppDestination.SemesterPicker -> SemesterSelectionScreen(
                                semesters = semesters,
                                selectedSemester = selectedSemester,
                                onBack = { destination = AppDestination.Profile },
                                onSelectSemester = { sem ->
                                    scope.launch {
                                        repo.selectSemester(sem)
                                        destination = AppDestination.Shell
                                    }
                                },
                            )
                            AppDestination.CoursePage -> CoursePageScreen(
                                repo = repo,
                                onBack = { destination = AppDestination.Shell },
                                onOpenDownloads = { destination = AppDestination.Downloads },
                            )
                            AppDestination.Academics -> AcademicsScreen(
                                repo = repo,
                                onBack = { destination = AppDestination.Shell },
                            )
                            AppDestination.Downloads -> DownloadsScreen(
                                repo = repo,
                                onBack = { destination = AppDestination.Shell },
                            )
                            is AppDestination.CampusService -> CampusServiceDetailScreen(
                                repo = repo,
                                serviceType = dest.type,
                                onBack = { destination = AppDestination.Shell },
                            )
                        }
                        }
                    }
                }
                OtpPromptOverlay(
                    repo = repo,
                    modifier = Modifier.fillMaxSize(),
                )
                WebVerifyOverlay(repo = repo)
                    }
                }
            }
        }
    }
}
