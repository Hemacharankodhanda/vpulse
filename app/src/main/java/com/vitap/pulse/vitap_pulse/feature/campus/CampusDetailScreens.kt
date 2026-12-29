package com.vitap.pulse.vitap_pulse.feature.campus

import android.widget.Toast
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.vitap.pulse.vitap_pulse.core.model.*
import com.vitap.pulse.vitap_pulse.core.repository.PulseRepository
import com.vitap.pulse.vitap_pulse.core.repository.UiState
import com.vitap.pulse.vitap_pulse.ui.components.*
import com.vitap.pulse.vitap_pulse.ui.theme.AppTheme
import com.vitap.pulse.vitap_pulse.ui.theme.DesignStyle
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.util.Locale

@Composable
fun CampusServiceDetailScreen(
    repo: PulseRepository,
    serviceType: CampusServiceType,
    onBack: () -> Unit,
) {
    val theme = AppTheme.current
    val colors = theme.colors
    val campusState by repo.campus.collectAsState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(Unit) {
        repo.refreshCampus()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(colors.background)
            .statusBarsPadding(),
    ) {
        ScreenHeader(
            overline = "CAMPUS SERVICE",
            title = serviceType.title,
            leading = {
                RoundedIconButton(
                    icon = Icons.Rounded.ArrowBack,
                    contentDescription = "Back",
                    onClick = onBack,
                )
            },
            action = {
                RoundedIconButton(
                    icon = Icons.Rounded.Refresh,
                    contentDescription = "Refresh",
                    onClick = { scope.launch { repo.refreshCampus(force = true) } },
                )
            },
        )

        if (serviceType == CampusServiceType.FACULTY) {
            val facultyList = (campusState as? UiState.Data)?.value?.facultyList
                ?.takeIf { list -> list.any { it.name.isNotBlank() } }
                ?: remember { repo.getStaticFaculty() }
            FacultyContent(repo, facultyList)
        } else {
            when (val state = campusState) {
                UiState.Loading -> SkeletonCardList(count = 5, cardHeight = 82.dp)
                is UiState.Error -> Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 12.dp)) {
                    ErrorCard(
                        message = state.message,
                        onRetry = { scope.launch { repo.refreshCampus(force = true) } },
                    )
                }
                is UiState.Data -> {
                    val data = state.value
                    when (serviceType) {
                        CampusServiceType.OUTINGS -> OutingsContent(repo, data.outings)
                        CampusServiceType.BIOMETRIC -> BiometricContent(repo, data.biometrics)
                        CampusServiceType.FINANCE -> FinanceContent(data.pendingFees, data.feeReceipts)
                        CampusServiceType.TASKS -> TasksContent(data.assignments)
                        CampusServiceType.FACULTY -> FacultyContent(repo, data.facultyList)
                        CampusServiceType.MENTOR -> MentorContent(data.mentor)
                        CampusServiceType.CALENDAR -> CalendarContent(data.calendarDays)
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun OutingsContent(repo: PulseRepository, outings: List<OutingPass>) {
    val theme = AppTheme.current
    val colors = theme.colors
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var downloadingId by remember { mutableStateOf<String?>(null) }
    var showApplySheet by remember { mutableStateOf(false) }
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp

    Column(modifier = Modifier.fillMaxSize()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = theme.spacing.screenHorizontal, vertical = 4.dp),
            horizontalArrangement = Arrangement.End,
        ) {
            FilledTonalButton(
                onClick = { showApplySheet = true },
                shape = theme.shapes.button,
            ) {
                Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text("Apply Outing")
            }
        }

        if (outings.isEmpty()) {
            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                EmptyStateCard(Icons.Rounded.DirectionsBus, "No outing passes", "Tap Apply Outing to submit a request.")
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(
                    start = theme.spacing.screenHorizontal,
                    end = theme.spacing.screenHorizontal,
                    top = 8.dp,
                    bottom = bottomInset,
                ),
                verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
            ) {
                itemsIndexed(outings, key = { idx, it -> "${idx}_${it.type}_${it.id}" }) { _, pass ->
                    Surface(
                        shape = theme.shapes.group,
                        color = colors.surfaceContainer,
                        modifier = Modifier.fillMaxWidth().designCardBorder(),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(theme.spacing.cardPadding),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = pass.placeOfVisit.ifBlank { pass.type },
                                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                    color = colors.onSurface,
                                )
                                Text(
                                    text = "${pass.fromDate} → ${pass.toDate}",
                                    style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont),
                                    color = colors.onSurfaceVariant,
                                )
                                if (pass.status.isNotEmpty()) {
                                    Spacer(Modifier.height(6.dp))
                                    StatusChip(label = pass.status)
                                }
                            }
                            if (!pass.downloadUrl.isNullOrBlank()) {
                                FilledTonalIconButton(
                                    enabled = downloadingId != pass.id,
                                    onClick = {
                                        downloadingId = pass.id
                                        scope.launch {
                                            val saved = runCatching { repo.downloadOutpass(pass) }.getOrNull()
                                            downloadingId = null
                                            if (saved != null) repo.downloads.openFile(saved)
                                            else Toast.makeText(context, "Download failed", Toast.LENGTH_SHORT).show()
                                        }
                                    },
                                ) {
                                    Icon(Icons.Rounded.Download, contentDescription = "Download outpass")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showApplySheet) {
        ModalBottomSheet(
            onDismissRequest = { showApplySheet = false },
            shape = theme.shapes.sheet,
            containerColor = colors.surfaceContainerLow,
        ) {
            var isWeekend by remember { mutableStateOf(true) }
            var place by remember { mutableStateOf("") }
            var purpose by remember { mutableStateOf("") }
            var contact by remember { mutableStateOf("") }
            var outDate by remember { mutableStateOf(LocalDate.now()) }
            var inDate by remember { mutableStateOf(LocalDate.now().plusDays(1)) }
            var showOutPicker by remember { mutableStateOf(false) }
            var showInPicker by remember { mutableStateOf(false) }
            var submitting by remember { mutableStateOf(false) }

            val dateFormatter = DateTimeFormatter.ofPattern("dd-MMM-yyyy", Locale.US)

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = theme.spacing.sheetHorizontal)
                    .padding(bottom = theme.spacing.sheetBottom),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    text = "Apply Outing",
                    style = MaterialTheme.typography.titleLarge.copy(
                        fontFamily = theme.typography.displayFont,
                        fontWeight = FontWeight.Bold,
                    ),
                    color = colors.onSurface,
                )
                AppSegmentedControl(
                    options = listOf("Weekend", "General"),
                    selectedIndex = if (isWeekend) 0 else 1,
                    onSelect = { isWeekend = it == 0 },
                )
                OutlinedTextField(
                    value = place,
                    onValueChange = { place = it },
                    label = { Text("Place of visit") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = purpose,
                    onValueChange = { purpose = it },
                    label = { Text("Purpose") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    OutlinedButton(
                        onClick = { showOutPicker = true },
                        shape = theme.shapes.button,
                        modifier = Modifier.weight(1f),
                    ) {
                        Icon(Icons.Rounded.CalendarToday, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(outDate.format(dateFormatter))
                    }
                    if (!isWeekend) {
                        OutlinedButton(
                            onClick = { showInPicker = true },
                            shape = theme.shapes.button,
                            modifier = Modifier.weight(1f),
                        ) {
                            Icon(Icons.Rounded.CalendarToday, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(inDate.format(dateFormatter))
                        }
                    }
                }
                if (isWeekend) {
                    OutlinedTextField(
                        value = contact,
                        onValueChange = { contact = it },
                        label = { Text("Contact number") },
                        singleLine = true,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                Button(
                    enabled = !submitting && place.isNotBlank() && purpose.isNotBlank(),
                    shape = theme.shapes.button,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = if (theme.style == DesignStyle.NOTHING_OS) colors.onSurface else colors.primary,
                        contentColor = if (theme.style == DesignStyle.NOTHING_OS) colors.surface else colors.onPrimary,
                    ),
                    onClick = {
                        submitting = true
                        scope.launch {
                            val res = runCatching {
                                if (isWeekend) {
                                    repo.applyWeekendOuting(
                                        place = place,
                                        purpose = purpose,
                                        dateDdMmmYyyy = outDate.format(dateFormatter),
                                        timeSlot = "09:30 AM - 06:30 PM",
                                        contactNumber = contact,
                                    )
                                } else {
                                    repo.applyGeneralOuting(
                                        place = place,
                                        purpose = purpose,
                                        outDateDdMmmYyyy = outDate.format(dateFormatter),
                                        outHour = "09",
                                        outMin = "00",
                                        inDateDdMmmYyyy = inDate.format(dateFormatter),
                                        inHour = "18",
                                        inMin = "00",
                                    )
                                }
                            }
                            submitting = false
                            res.onSuccess { msg ->
                                Toast.makeText(context, msg, Toast.LENGTH_LONG).show()
                                showApplySheet = false
                            }.onFailure { err ->
                                Toast.makeText(context, err.message ?: "Outing request failed", Toast.LENGTH_LONG).show()
                            }
                        }
                    },
                    modifier = Modifier.fillMaxWidth().height(50.dp),
                ) {
                    Text(if (submitting) "Submitting..." else "Submit Request", fontWeight = FontWeight.SemiBold)
                }
            }

            if (showOutPicker) {
                val pickerState = rememberDatePickerState()
                DatePickerDialog(
                    onDismissRequest = { showOutPicker = false },
                    confirmButton = {
                        TextButton(onClick = {
                            pickerState.selectedDateMillis?.let { ms ->
                                outDate = java.time.Instant.ofEpochMilli(ms)
                                    .atZone(java.time.ZoneId.systemDefault())
                                    .toLocalDate()
                            }
                            showOutPicker = false
                        }) { Text("OK") }
                    },
                ) { DatePicker(state = pickerState) }
            }

            if (showInPicker) {
                val pickerState = rememberDatePickerState()
                DatePickerDialog(
                    onDismissRequest = { showInPicker = false },
                    confirmButton = {
                        TextButton(onClick = {
                            pickerState.selectedDateMillis?.let { ms ->
                                inDate = java.time.Instant.ofEpochMilli(ms)
                                    .atZone(java.time.ZoneId.systemDefault())
                                    .toLocalDate()
                            }
                            showInPicker = false
                        }) { Text("OK") }
                    },
                ) { DatePicker(state = pickerState) }
            }
        }
    }
}

@Composable
private fun BiometricContent(repo: PulseRepository, todayLogs: List<BiometricLog>) {
    val theme = AppTheme.current
    val colors = theme.colors
    var selectedDate by remember { mutableStateOf(LocalDate.now()) }
    var logs by remember(todayLogs) { mutableStateOf(todayLogs) }
    var loading by remember { mutableStateOf(false) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp

    fun loadDate(date: LocalDate) {
        selectedDate = date
        errorMsg = null
        if (date == LocalDate.now()) {
            logs = todayLogs
            return
        }
        loading = true
        scope.launch {
            runCatching { repo.fetchBiometricsForDate(date) }
                .onSuccess { logs = it }
                .onFailure { err ->
                    if (err is kotlinx.coroutines.CancellationException) throw err
                    errorMsg = err.message ?: "Failed to load biometric logs"
                }
            loading = false
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = theme.spacing.screenHorizontal, vertical = 4.dp),
        ) {
            RoundedIconButton(
                icon = Icons.Rounded.ChevronLeft,
                contentDescription = "Previous day",
                onClick = { loadDate(selectedDate.minusDays(1)) },
            )
            Spacer(Modifier.width(12.dp))
            Text(
                text = selectedDate.format(DateTimeFormatter.ofPattern("EEE, d MMM yyyy", Locale.US)),
                style = MaterialTheme.typography.titleSmall.copy(
                    fontFamily = theme.typography.monoFont,
                    fontWeight = FontWeight.SemiBold,
                ),
                color = colors.onSurface,
                modifier = Modifier.weight(1f),
            )
            if (selectedDate != LocalDate.now()) {
                TextButton(onClick = { loadDate(LocalDate.now()) }) {
                    Text("Today")
                }
            }
        }
        if (loading) {
            SkeletonCardList(count = 4, cardHeight = 68.dp)
        } else if (errorMsg != null) {
            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                ErrorCard(message = errorMsg!!, onRetry = { loadDate(selectedDate) })
            }
        } else if (logs.isEmpty()) {
            Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
                EmptyStateCard(Icons.Rounded.Fingerprint, "No biometric logs", "No punch records found for this date.")
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(
                    start = theme.spacing.screenHorizontal,
                    end = theme.spacing.screenHorizontal,
                    top = 8.dp,
                    bottom = bottomInset,
                ),
            ) {
                item(key = "bio_group") {
                    AppInsetGroup {
                        logs.forEachIndexed { idx, log ->
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(
                                        horizontal = theme.spacing.groupRowPaddingH,
                                        vertical = theme.spacing.groupRowPaddingV,
                                    ),
                            ) {
                                Box(
                                    contentAlignment = Alignment.Center,
                                    modifier = Modifier
                                        .size(38.dp)
                                        .clip(theme.shapes.iconContainer)
                                        .background(colors.secondaryContainer),
                                ) {
                                    Icon(Icons.Rounded.Fingerprint, contentDescription = null, tint = colors.onSecondaryContainer, modifier = Modifier.size(19.dp))
                                }
                                Spacer(Modifier.width(12.dp))
                                Column {
                                    Text(
                                        text = log.inTime,
                                        style = MaterialTheme.typography.titleSmall.copy(
                                            fontFamily = theme.typography.monoFont,
                                            fontWeight = FontWeight.SemiBold,
                                        ),
                                        color = colors.onSurface,
                                    )
                                    Text(log.location, style = MaterialTheme.typography.bodySmall, color = colors.onSurfaceVariant)
                                }
                            }
                            if (idx < logs.lastIndex) {
                                AppInsetDivider(insetStart = 66.dp, modifier = Modifier.padding(end = 16.dp))
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun FinanceContent(pending: List<PendingFee>, receipts: List<FeeReceipt>) {
    val theme = AppTheme.current
    val colors = theme.colors
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp
    LazyColumn(
        contentPadding = PaddingValues(
            start = theme.spacing.screenHorizontal,
            end = theme.spacing.screenHorizontal,
            top = 6.dp,
            bottom = bottomInset,
        ),
        verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
    ) {
        item {
            AppSectionLabel(text = "Pending Fees")
        }
        if (pending.isEmpty()) {
            item {
                EmptyStateCard(Icons.Rounded.CheckCircle, "No pending fees", "All university dues are cleared.")
            }
        } else {
            item {
                AppInsetGroup {
                    pending.forEachIndexed { idx, fee ->
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = theme.spacing.groupRowPaddingH, vertical = theme.spacing.groupRowPaddingV),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(fee.feesHeads, style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold), color = colors.onSurface)
                                Text("Due: ${fee.endDate}", style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont), color = colors.onSurfaceVariant)
                            }
                            Text(
                                text = "₹${fee.amount.toInt()}",
                                style = MaterialTheme.typography.titleMedium.copy(
                                    fontFamily = theme.typography.monoFont,
                                    fontWeight = FontWeight.Bold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = colors.danger,
                            )
                        }
                        if (idx < pending.lastIndex) {
                            AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
                        }
                    }
                }
            }
        }
        item {
            Spacer(Modifier.height(6.dp))
            AppSectionLabel(text = "Receipts")
        }
        if (receipts.isEmpty()) {
            item {
                EmptyStateCard(Icons.Rounded.ReceiptLong, "No payment receipts", "Past fee receipts will appear here.")
            }
        } else {
            item {
                AppInsetGroup {
                    receipts.forEachIndexed { idx, r ->
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = theme.spacing.groupRowPaddingH, vertical = theme.spacing.groupRowPaddingV),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text("Receipt #${r.receiptNo}", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold), color = colors.onSurface)
                                Text(r.date, style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont), color = colors.onSurfaceVariant)
                            }
                            Text(
                                text = "₹${r.amount.toInt()}",
                                style = MaterialTheme.typography.titleSmall.copy(
                                    fontFamily = theme.typography.monoFont,
                                    fontWeight = FontWeight.SemiBold,
                                    fontFeatureSettings = "tnum",
                                ),
                                color = colors.onSurface,
                            )
                        }
                        if (idx < receipts.lastIndex) {
                            AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun TasksContent(assignments: List<AssignmentItem>) {
    val theme = AppTheme.current
    val colors = theme.colors
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp
    if (assignments.isEmpty()) {
        Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
            EmptyStateCard(Icons.Rounded.Assignment, "No assignments", "No digital assignments found.")
        }
        return
    }
    LazyColumn(
        contentPadding = PaddingValues(
            start = theme.spacing.screenHorizontal,
            end = theme.spacing.screenHorizontal,
            top = 6.dp,
            bottom = bottomInset,
        ),
        verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
    ) {
        items(assignments) { a ->
            val parsed = CourseDisplay.parse(a.courseTitle, a.courseCode)
            Surface(
                shape = theme.shapes.group,
                color = colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Column(
                    modifier = Modifier.padding(theme.spacing.cardPadding),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    Text(
                        text = parsed.name,
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.onSurface,
                    )
                    Text(
                        text = "${parsed.code} · ${a.assignmentTitle}",
                        style = MaterialTheme.typography.bodySmall,
                        color = colors.onSurfaceVariant,
                    )
                    if (a.dueDate.isNotEmpty() || a.submissionStatus.isNotEmpty()) {
                        Spacer(Modifier.height(4.dp))
                        StatusChip(
                            label = listOf(a.dueDate, a.submissionStatus).filter { it.isNotEmpty() }.joinToString(" · "),
                            containerColor = if (a.isSubmitted) colors.safeContainer else colors.cautionContainer,
                            contentColor = if (a.isSubmitted) colors.onSafeContainer else colors.onCautionContainer,
                        )
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun FacultyContent(repo: PulseRepository, facultyList: List<FacultyMember>) {
    val theme = AppTheme.current
    val colors = theme.colors
    var query by remember { mutableStateOf("") }
    var selectedSchool by remember { mutableStateOf("All") }
    var selectedFaculty by remember { mutableStateOf<FacultyMember?>(null) }
    var detailedFaculty by remember { mutableStateOf<FacultyMember?>(null) }
    var loadingDetails by remember { mutableStateOf(false) }
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp

    val schools = remember(facultyList) {
        listOf("All") + facultyList.mapNotNull { it.school.takeIf { s -> s.isNotBlank() } }.distinct().sorted()
    }
    val filtered = remember(facultyList, query, selectedSchool) {
        facultyList.filter { f ->
            (selectedSchool == "All" || f.school == selectedSchool) &&
                (query.isBlank() || f.name.contains(query, ignoreCase = true) || f.cabin.contains(query, ignoreCase = true))
        }
    }

    LaunchedEffect(selectedFaculty) {
        val base = selectedFaculty ?: return@LaunchedEffect
        detailedFaculty = base
        loadingDetails = true
        detailedFaculty = repo.fetchFacultyDetails(base)
        loadingDetails = false
    }

    Column(modifier = Modifier.fillMaxSize()) {
        OutlinedTextField(
            value = query,
            onValueChange = { query = it },
            placeholder = { Text("Search faculty or cabin...") },
            leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null) },
            singleLine = true,
            shape = RoundedCornerShape(16.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = theme.spacing.screenHorizontal),
        )
        Spacer(Modifier.height(8.dp))
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier
                .horizontalScroll(rememberScrollState())
                .padding(horizontal = theme.spacing.screenHorizontal),
        ) {
            schools.forEach { school ->
                FilterChip(
                    selected = selectedSchool == school,
                    onClick = { selectedSchool = school },
                    label = { Text(school) },
                )
            }
        }
        LazyColumn(
            contentPadding = PaddingValues(
                start = theme.spacing.screenHorizontal,
                end = theme.spacing.screenHorizontal,
                top = 8.dp,
                bottom = bottomInset,
            ),
            verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
        ) {
            itemsIndexed(filtered.take(80), key = { idx, f -> "${idx}_${f.id}_${f.name}" }) { _, f ->
                Surface(
                    onClick = { selectedFaculty = f },
                    shape = theme.shapes.group,
                    color = colors.surfaceContainer,
                    modifier = Modifier.fillMaxWidth().designCardBorder(),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.padding(14.dp),
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = f.name,
                                style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                color = colors.onSurface,
                            )
                            Text(
                                text = listOf(f.designation, f.school, f.cabin).filter { it.isNotBlank() }.joinToString(" · "),
                                style = MaterialTheme.typography.bodySmall,
                                color = colors.onSurfaceVariant,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        Spacer(Modifier.width(8.dp))
                        Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = colors.onSurfaceVariant, modifier = Modifier.size(18.dp))
                    }
                }
            }
        }
    }

    detailedFaculty?.let { f ->
        ModalBottomSheet(
            onDismissRequest = {
                selectedFaculty = null
                detailedFaculty = null
            },
            shape = theme.shapes.sheet,
            containerColor = colors.surfaceContainerLow,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = theme.spacing.sheetHorizontal)
                    .padding(bottom = theme.spacing.sheetBottom),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = f.name,
                    style = MaterialTheme.typography.titleLarge.copy(
                        fontFamily = theme.typography.displayFont,
                        fontWeight = FontWeight.Bold,
                    ),
                    color = colors.onSurface,
                )
                if (f.designation.isNotBlank()) {
                    Text(f.designation, style = MaterialTheme.typography.bodyMedium, color = colors.primary)
                }
                if (loadingDetails) {
                    LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                }
                val infoPairs = listOfNotNull(
                    f.school.takeIf { it.isNotBlank() }?.let { "School" to it },
                    f.cabin.takeIf { it.isNotBlank() }?.let { "Cabin" to it },
                    f.email.takeIf { it.isNotBlank() }?.let { "Email" to it },
                )
                if (infoPairs.isNotEmpty()) {
                    AppInsetGroup {
                        infoPairs.forEachIndexed { idx, (k, v) ->
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 16.dp, vertical = 12.dp),
                            ) {
                                Text(k, style = MaterialTheme.typography.labelMedium, color = colors.onSurfaceVariant, modifier = Modifier.width(68.dp))
                                Text(v, style = MaterialTheme.typography.bodyMedium, color = colors.onSurface, modifier = Modifier.weight(1f))
                            }
                            if (idx < infoPairs.lastIndex) {
                                AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
                            }
                        }
                    }
                }
                if (f.officeHours.isNotEmpty()) {
                    Spacer(Modifier.height(2.dp))
                    AppSectionLabel(text = "Open Hours")
                    AppInsetGroup {
                        f.officeHours.forEachIndexed { idx, oh ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 16.dp, vertical = 10.dp),
                            ) {
                                Text(oh.day, style = MaterialTheme.typography.bodySmall.copy(fontWeight = FontWeight.SemiBold), color = colors.onSurface, modifier = Modifier.width(96.dp))
                                Text(oh.timings, style = MaterialTheme.typography.bodySmall.copy(fontFamily = theme.typography.monoFont), color = colors.onSurfaceVariant)
                            }
                            if (idx < f.officeHours.lastIndex) {
                                AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun MentorContent(mentor: MentorInfo?) {
    val theme = AppTheme.current
    val colors = theme.colors
    if (mentor == null || mentor.name.isBlank()) {
        Box(Modifier.padding(horizontal = theme.spacing.screenHorizontal, vertical = 16.dp)) {
            EmptyStateCard(Icons.Rounded.PersonPin, "No mentor assigned", "Mentor details are not available in VTOP yet.")
        }
        return
    }
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp
    val detailRows = listOfNotNull(
        mentor.school.takeIf { it.isNotBlank() }?.let { "School" to it },
        mentor.cabin.takeIf { it.isNotBlank() }?.let { "Cabin" to it },
        mentor.email.takeIf { it.isNotBlank() }?.let { "Email" to it },
        mentor.phone.takeIf { it.isNotBlank() }?.let { "Phone" to it },
    )
    LazyColumn(
        contentPadding = PaddingValues(
            start = theme.spacing.screenHorizontal,
            end = theme.spacing.screenHorizontal,
            top = 6.dp,
            bottom = bottomInset,
        ),
        verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
    ) {
        item {
            Surface(
                shape = theme.shapes.card,
                color = colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Column(modifier = Modifier.padding(theme.spacing.cardPadding), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        text = mentor.name,
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontFamily = theme.typography.displayFont,
                            fontWeight = FontWeight.Bold,
                        ),
                        color = colors.onSurface,
                    )
                    if (mentor.designation.isNotBlank()) {
                        Text(mentor.designation, style = MaterialTheme.typography.bodyMedium, color = colors.primary)
                    }
                }
            }
        }
        if (detailRows.isNotEmpty()) {
            item {
                AppInsetGroup {
                    detailRows.forEachIndexed { idx, (lbl, valStr) ->
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp, vertical = 14.dp),
                        ) {
                            Text(lbl, style = MaterialTheme.typography.labelMedium, color = colors.onSurfaceVariant, modifier = Modifier.width(72.dp))
                            Text(valStr, style = MaterialTheme.typography.bodyMedium, color = colors.onSurface, modifier = Modifier.weight(1f))
                        }
                        if (idx < detailRows.lastIndex) {
                            AppInsetDivider(insetStart = 16.dp, modifier = Modifier.padding(end = 16.dp))
                        }
                    }
                }
            }
        }
    }
}

private data class CalendarDisplayEntry(
    val date: LocalDate?,
    val endDate: LocalDate? = null,
    val groupedDays: List<LocalDate> = emptyList(),
    val title: String,
    val eventType: String,
    val isHoliday: Boolean,
    val isExamDay: Boolean,
    val isInstructional: Boolean,
)

@Composable
private fun CalendarContent(days: List<AcademicCalendarDay>) {
    val theme = AppTheme.current
    val colors = theme.colors
    var currentMonth by remember { mutableStateOf(YearMonth.now()) }
    var selectedDate by remember { mutableStateOf<LocalDate?>(null) }
    var filter by remember { mutableStateOf("All") }
    val expandedGroups = remember { mutableStateMapOf<String, Boolean>() }
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding() + 20.dp

    val parsedMap = remember(days) {
        days.mapNotNull { d -> parseCalDate(d.date)?.let { it to d } }
            .groupBy({ it.first }, { it.second })
    }

    val entries = remember(days, filter) {
        val filtered = days.filter { d ->
            when (filter) {
                "Instructional" -> d.isInstructionalDay
                "Holidays" -> d.isHoliday
                "Exams" -> d.isExamDay
                else -> !d.isInstructionalDay
            }
        }
        groupConsecutiveCalendarEntries(filtered, isInstructionalMode = filter == "Instructional")
    }

    LazyColumn(
        state = listState,
        contentPadding = PaddingValues(
            start = theme.spacing.screenHorizontal,
            end = theme.spacing.screenHorizontal,
            top = 6.dp,
            bottom = bottomInset,
        ),
        verticalArrangement = Arrangement.spacedBy(theme.spacing.itemGap),
        modifier = Modifier.fillMaxSize(),
    ) {
        item(key = "month_grid") {
            Surface(
                shape = theme.shapes.card,
                color = colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth().designCardBorder(),
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                        FilledTonalIconButton(onClick = { currentMonth = currentMonth.minusMonths(1) }, modifier = Modifier.size(34.dp)) {
                            Icon(Icons.Rounded.ChevronLeft, contentDescription = "Previous month")
                        }
                        Text(
                            text = currentMonth.format(DateTimeFormatter.ofPattern("MMMM yyyy", Locale.US)),
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.SemiBold),
                            modifier = Modifier.weight(1f),
                            textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                        )
                        FilledTonalIconButton(onClick = { currentMonth = currentMonth.plusMonths(1) }, modifier = Modifier.size(34.dp)) {
                            Icon(Icons.Rounded.ChevronRight, contentDescription = "Next month")
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    Row(modifier = Modifier.fillMaxWidth()) {
                        listOf("S", "M", "T", "W", "T", "F", "S").forEach { wd ->
                            Box(contentAlignment = Alignment.Center, modifier = Modifier.weight(1f)) {
                                Text(wd, style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold), color = colors.primary)
                            }
                        }
                    }
                    Spacer(Modifier.height(6.dp))
                    val firstDay = currentMonth.atDay(1)
                    val firstWeekday = firstDay.dayOfWeek.value % 7
                    val daysInMonth = currentMonth.lengthOfMonth()
                    val rowCount = ((firstWeekday + daysInMonth + 6) / 7)
                    val today = LocalDate.now()

                    for (r in 0 until rowCount) {
                        Row(modifier = Modifier.fillMaxWidth().padding(vertical = 2.dp)) {
                            for (c in 0 until 7) {
                                val cellIdx = r * 7 + c
                                val dayNum = cellIdx - firstWeekday + 1
                                if (dayNum !in 1..daysInMonth) {
                                    Box(modifier = Modifier.weight(1f).height(40.dp))
                                } else {
                                    val cellDate = currentMonth.atDay(dayNum)
                                    val evs = parsedMap[cellDate] ?: emptyList()
                                    val hasExam = evs.any { it.isExamDay }
                                    val hasHoliday = evs.any { it.isHoliday }
                                    val hasEvent = evs.any { !it.isInstructionalDay && !it.isExamDay && !it.isHoliday }
                                    val isToday = cellDate == today
                                    val isSelected = cellDate == selectedDate

                                    Column(
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        verticalArrangement = Arrangement.Center,
                                        modifier = Modifier
                                            .weight(1f)
                                            .height(40.dp)
                                            .clip(CircleShape)
                                            .background(
                                                when {
                                                    isToday -> colors.primary
                                                    isSelected -> colors.secondaryContainer
                                                    else -> Color.Transparent
                                                },
                                            )
                                            .clickable {
                                                selectedDate = if (isSelected) null else cellDate
                                                val targetIdx = entries.indexOfFirst { e ->
                                                    e.date != null && (e.date == cellDate || (e.endDate != null && !cellDate.isBefore(e.date) && !cellDate.isAfter(e.endDate)))
                                                }
                                                if (targetIdx >= 0) {
                                                    scope.launch { listState.animateScrollToItem(targetIdx + 2) }
                                                }
                                            },
                                    ) {
                                        Box(contentAlignment = Alignment.Center, modifier = Modifier.height(18.dp)) {
                                            Text(
                                                text = dayNum.toString(),
                                                style = MaterialTheme.typography.labelMedium.copy(
                                                    fontWeight = if (isToday || isSelected) FontWeight.Bold else FontWeight.Medium,
                                                ),
                                                color = when {
                                                    isToday -> colors.onPrimary
                                                    isSelected -> colors.onSecondaryContainer
                                                    else -> colors.onSurface
                                                },
                                            )
                                        }
                                        Spacer(Modifier.height(4.dp))
                                        Row(
                                            horizontalArrangement = Arrangement.spacedBy(2.dp),
                                            modifier = Modifier.height(5.dp),
                                        ) {
                                            if (hasExam) DotCircle(if (isToday) colors.onPrimary else lerp(colors.danger, colors.dangerContainer, 0.35f))
                                            if (hasHoliday) DotCircle(if (isToday) colors.onPrimary else MaterialTheme.colorScheme.tertiary)
                                            if (hasEvent) DotCircle(if (isToday) colors.onPrimary else colors.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        item(key = "filters") {
            Row(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                modifier = Modifier.horizontalScroll(rememberScrollState()),
            ) {
                listOf("All" to "All Events", "Instructional" to "Instructional Days", "Holidays" to "Holidays", "Exams" to "Examinations")
                    .forEach { (key, label) ->
                        FilterChip(
                            selected = filter == key,
                            onClick = { filter = key },
                            label = { Text(label) },
                        )
                    }
            }
        }

        if (entries.isEmpty()) {
            item(key = "empty") {
                EmptyStateCard(Icons.Rounded.EventBusy, "No calendar events", "No academic calendar entries match the selected filter.")
            }
        } else {
            items(entries.size, key = { idx -> "${idx}_${entries[idx].title}" }) { idx ->
                val entry = entries[idx]
                val dotColor = when {
                    entry.isHoliday -> MaterialTheme.colorScheme.tertiary
                    entry.isExamDay -> lerp(colors.danger, colors.dangerContainer, 0.35f)
                    entry.isInstructional -> colors.onSurfaceVariant
                    else -> colors.secondary
                }
                val isGroup = entry.groupedDays.size > 1
                val groupKey = "${entry.date}_${entry.title}"
                val isExpanded = isGroup && expandedGroups[groupKey] == true
                val isHighlighted = selectedDate != null && entry.date != null &&
                    (entry.endDate == null && entry.date == selectedDate ||
                        (entry.endDate != null && !selectedDate!!.isBefore(entry.date) && !selectedDate!!.isAfter(entry.endDate)))

                val tileTop = when {
                    entry.date == null -> "—"
                    isGroup && entry.endDate != null && entry.date.month == entry.endDate.month ->
                        "${entry.date.dayOfMonth}-${entry.endDate.dayOfMonth}"
                    else -> entry.date.dayOfMonth.toString()
                }
                val tileBottom = entry.date?.let { d ->
                    if (isGroup && entry.endDate != null) d.format(DateTimeFormatter.ofPattern("MMM", Locale.US))
                    else d.format(DateTimeFormatter.ofPattern("EEE", Locale.US))
                }

                Surface(
                    onClick = { if (isGroup) expandedGroups[groupKey] = !isExpanded },
                    shape = if (theme.style == DesignStyle.NOTHING_OS) theme.shapes.group else groupedItemShape(idx, entries.size),
                    color = if (isHighlighted) colors.primaryContainer.copy(alpha = 0.5f) else colors.surfaceContainer,
                    border = if (theme.borders.cardWidth > 0.dp) BorderStroke(theme.borders.cardWidth, theme.borders.cardColor) else null,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(modifier = Modifier.padding(14.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(
                                contentAlignment = Alignment.Center,
                                modifier = Modifier
                                    .size(width = if (isGroup) 52.dp else 44.dp, height = 44.dp)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (isHighlighted) colors.primary else colors.surfaceContainerHighest),
                            ) {
                                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                    Text(
                                        text = tileTop,
                                        style = MaterialTheme.typography.labelLarge.copy(
                                            fontSize = if (isGroup) 11.5.sp else 14.sp,
                                            fontWeight = FontWeight.Bold,
                                        ),
                                        color = if (isHighlighted) colors.onPrimary else colors.onSurface,
                                    )
                                    if (tileBottom != null) {
                                        Text(
                                            text = tileBottom,
                                            style = MaterialTheme.typography.labelSmall.copy(fontSize = 10.sp),
                                            color = if (isHighlighted) colors.onPrimary else colors.onSurfaceVariant,
                                        )
                                    }
                                }
                            }
                            Spacer(Modifier.width(12.dp))
                            DotCircle(dotColor, size = 7.dp)
                            Spacer(Modifier.width(10.dp))
                            Text(
                                text = entry.title,
                                style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Medium),
                                modifier = Modifier.weight(1f),
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                            if (isGroup) {
                                Icon(
                                    if (isExpanded) Icons.Rounded.ExpandLess else Icons.Rounded.ExpandMore,
                                    contentDescription = null,
                                    tint = colors.onSurfaceVariant,
                                )
                            }
                        }
                        if (isGroup) {
                            AnimatedVisibility(visible = isExpanded) {
                                @OptIn(ExperimentalLayoutApi::class)
                                FlowRow(
                                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                                    verticalArrangement = Arrangement.spacedBy(8.dp),
                                    modifier = Modifier.padding(top = 12.dp, start = 64.dp),
                                ) {
                                    entry.groupedDays.forEach { d ->
                                        Surface(
                                            shape = RoundedCornerShape(50),
                                            color = colors.surfaceContainerHighest,
                                        ) {
                                            Row(
                                                verticalAlignment = Alignment.CenterVertically,
                                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp),
                                            ) {
                                                DotCircle(dotColor, size = 5.dp)
                                                Spacer(Modifier.width(6.dp))
                                                Text(
                                                    text = d.format(DateTimeFormatter.ofPattern("EEE, d MMM", Locale.US)),
                                                    style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                                                )
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun DotCircle(color: Color, size: androidx.compose.ui.unit.Dp = 4.dp) {
    Box(
        modifier = Modifier
            .size(size)
            .clip(CircleShape)
            .background(color),
    )
}

private fun parseCalDate(raw: String): LocalDate? {
    val trimmed = raw.trim()
    if (trimmed.isEmpty()) return null
    val normalized = Regex("\\b([A-Za-z]{3,})\\b").replace(trimmed) { m ->
        m.value.lowercase().replaceFirstChar { it.uppercase() }
    }
    for (fmt in listOf("dd-MMM-yyyy", "d-MMM-yyyy", "dd-MMM-yy", "d-MMM-yy", "yyyy-MM-dd", "dd/MM/yyyy")) {
        runCatching {
            return LocalDate.parse(normalized, DateTimeFormatter.ofPattern(fmt, Locale.US))
        }
    }
    return null
}

private fun groupConsecutiveCalendarEntries(
    days: List<AcademicCalendarDay>,
    isInstructionalMode: Boolean,
): List<CalendarDisplayEntry> {
    val parsed = days.mapNotNull { d ->
        val dt = parseCalDate(d.date) ?: return@mapNotNull null
        val title = if (isInstructionalMode) "Working days" else cleanCalendarTitle(d.description, isHoliday = d.isHoliday)
        Triple(dt, d, title)
    }.sortedBy { it.first }

    if (parsed.isEmpty()) return emptyList()
    val out = mutableListOf<CalendarDisplayEntry>()
    var start = parsed.first()
    var end = parsed.first()
    val dates = mutableListOf(start.first)

    fun flush() {
        val displayTitle = if (dates.size > 1) "${start.third} · ${dates.size} days" else start.third
        out.add(
            CalendarDisplayEntry(
                date = start.first,
                endDate = if (dates.size > 1) end.first else null,
                groupedDays = dates.toList(),
                title = displayTitle,
                eventType = start.second.eventType,
                isHoliday = start.second.isHoliday,
                isExamDay = start.second.isExamDay,
                isInstructional = start.second.isInstructionalDay,
            ),
        )
    }

    for (i in 1 until parsed.size) {
        val cur = parsed[i]
        val diff = java.time.temporal.ChronoUnit.DAYS.between(end.first, cur.first)
        if (diff <= 1 && cur.third.equals(start.third, ignoreCase = true)) {
            end = cur
            if (diff == 1L) dates.add(cur.first)
        } else {
            flush()
            start = cur
            end = cur
            dates.clear()
            dates.add(cur.first)
        }
    }
    flush()
    return out
}
