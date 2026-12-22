package com.vitap.pulse.vitap_pulse.feature.campus

import android.widget.Toast
import androidx.compose.animation.AnimatedVisibility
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
import com.vitap.pulse.vitap_pulse.ui.components.EmptyStateCard
import com.vitap.pulse.vitap_pulse.ui.components.ErrorCard
import com.vitap.pulse.vitap_pulse.ui.components.RoundedIconButton
import com.vitap.pulse.vitap_pulse.ui.components.ScreenHeader
import com.vitap.pulse.vitap_pulse.ui.components.StatusChip
import com.vitap.pulse.vitap_pulse.ui.components.groupedItemShape
import com.vitap.pulse.vitap_pulse.ui.theme.LocalSemanticColors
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
    val campusState by repo.campus.collectAsState()
    val scope = rememberCoroutineScope()

    LaunchedEffect(Unit) {
        repo.refreshCampus()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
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
                UiState.Loading -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator()
                }
                is UiState.Error -> Box(Modifier.padding(20.dp)) {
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
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    var downloadingId by remember { mutableStateOf<String?>(null) }
    var showApplySheet by remember { mutableStateOf(false) }

    Column(modifier = Modifier.fillMaxSize()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.End,
        ) {
            FilledTonalButton(onClick = { showApplySheet = true }) {
                Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text("Apply Outing")
            }
        }

        if (outings.isEmpty()) {
            Box(Modifier.padding(20.dp)) {
                EmptyStateCard(Icons.Rounded.DirectionsBus, "No outing passes", "Tap Apply Outing to submit a request.")
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(20.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                itemsIndexed(outings, key = { idx, it -> "${idx}_${it.type}_${it.id}" }) { _, pass ->
                    Surface(
                        shape = RoundedCornerShape(18.dp),
                        color = MaterialTheme.colorScheme.surfaceContainer,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(16.dp),
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(pass.placeOfVisit.ifBlank { pass.type }, style = MaterialTheme.typography.titleSmall)
                                Text("${pass.fromDate} → ${pass.toDate}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                if (pass.status.isNotEmpty()) {
                                    Spacer(Modifier.height(4.dp))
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
        ModalBottomSheet(onDismissRequest = { showApplySheet = false }) {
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
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("Apply Outing", style = MaterialTheme.typography.titleLarge)
                SingleChoiceSegmentedButtonRow(modifier = Modifier.fillMaxWidth()) {
                    SegmentedButton(
                        selected = isWeekend,
                        onClick = { isWeekend = true },
                        shape = SegmentedButtonDefaults.itemShape(index = 0, count = 2),
                        label = { Text("Weekend") },
                    )
                    SegmentedButton(
                        selected = !isWeekend,
                        onClick = { isWeekend = false },
                        shape = SegmentedButtonDefaults.itemShape(index = 1, count = 2),
                        label = { Text("General") },
                    )
                }
                OutlinedTextField(
                    value = place,
                    onValueChange = { place = it },
                    label = { Text("Place of visit") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = purpose,
                    onValueChange = { purpose = it },
                    label = { Text("Purpose") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                    OutlinedButton(onClick = { showOutPicker = true }, modifier = Modifier.weight(1f)) {
                        Icon(Icons.Rounded.CalendarToday, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(outDate.format(dateFormatter))
                    }
                    if (!isWeekend) {
                        OutlinedButton(onClick = { showInPicker = true }, modifier = Modifier.weight(1f)) {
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
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                Button(
                    enabled = !submitting && place.isNotBlank() && purpose.isNotBlank(),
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
                    modifier = Modifier.fillMaxWidth().height(48.dp),
                ) {
                    Text(if (submitting) "Submitting..." else "Submit Request")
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
    var selectedDate by remember { mutableStateOf(LocalDate.now()) }
    var logs by remember(todayLogs) { mutableStateOf(todayLogs) }
    var loading by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    fun loadDate(date: LocalDate) {
        selectedDate = date
        if (date == LocalDate.now()) {
            logs = todayLogs
            return
        }
        loading = true
        scope.launch {
            logs = runCatching { repo.fetchBiometricsForDate(date) }.getOrDefault(emptyList())
            loading = false
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp),
        ) {
            FilledTonalIconButton(onClick = { loadDate(selectedDate.minusDays(1)) }) {
                Icon(Icons.Rounded.ChevronLeft, contentDescription = "Previous day")
            }
            Spacer(Modifier.width(10.dp))
            Text(
                text = selectedDate.format(DateTimeFormatter.ofPattern("EEE, d MMM yyyy", Locale.US)),
                style = MaterialTheme.typography.titleSmall,
                modifier = Modifier.weight(1f),
            )
            if (selectedDate != LocalDate.now()) {
                TextButton(onClick = { loadDate(LocalDate.now()) }) {
                    Text("Today")
                }
            }
        }
        if (loading) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) { CircularProgressIndicator() }
        } else if (logs.isEmpty()) {
            Box(Modifier.padding(20.dp)) {
                EmptyStateCard(Icons.Rounded.Fingerprint, "No biometric logs", "No punch records found for this date.")
            }
        } else {
            LazyColumn(
                contentPadding = PaddingValues(20.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                items(logs) { log ->
                    Surface(
                        shape = RoundedCornerShape(16.dp),
                        color = MaterialTheme.colorScheme.surfaceContainer,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.padding(14.dp),
                        ) {
                            Icon(Icons.Rounded.Fingerprint, contentDescription = null, tint = MaterialTheme.colorScheme.primary)
                            Spacer(Modifier.width(12.dp))
                            Column {
                                Text(log.inTime, style = MaterialTheme.typography.titleSmall)
                                Text(log.location, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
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
    LazyColumn(
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        item {
            Text("PENDING FEES", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
        }
        if (pending.isEmpty()) {
            item {
                EmptyStateCard(Icons.Rounded.CheckCircle, "No pending fees", "All university dues are cleared.")
            }
        } else {
            items(pending) { fee ->
                Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surfaceContainer, modifier = Modifier.fillMaxWidth()) {
                    Row(modifier = Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(fee.feesHeads, style = MaterialTheme.typography.titleSmall)
                            Text("Due: ${fee.endDate}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        Text("₹${fee.amount.toInt()}", style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold))
                    }
                }
            }
        }
        item {
            Spacer(Modifier.height(6.dp))
            Text("RECEIPTS", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
        }
        items(receipts) { r ->
            Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surfaceContainer, modifier = Modifier.fillMaxWidth()) {
                Row(modifier = Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Receipt #${r.receiptNo}", style = MaterialTheme.typography.titleSmall)
                        Text(r.date, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Text("₹${r.amount.toInt()}", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold))
                }
            }
        }
    }
}

@Composable
private fun TasksContent(assignments: List<AssignmentItem>) {
    if (assignments.isEmpty()) {
        Box(Modifier.padding(20.dp)) {
            EmptyStateCard(Icons.Rounded.Assignment, "No assignments", "No digital assignments found.")
        }
        return
    }
    LazyColumn(
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        items(assignments) { a ->
            Surface(shape = RoundedCornerShape(18.dp), color = MaterialTheme.colorScheme.surfaceContainer, modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(a.courseTitle, style = MaterialTheme.typography.titleSmall)
                    Text("${a.courseCode} · ${a.assignmentTitle}", style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    if (a.dueDate.isNotEmpty() || a.submissionStatus.isNotEmpty()) {
                        Text("${a.dueDate} · ${a.submissionStatus}", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun FacultyContent(repo: PulseRepository, facultyList: List<FacultyMember>) {
    var query by remember { mutableStateOf("") }
    var selectedSchool by remember { mutableStateOf("All") }
    var selectedFaculty by remember { mutableStateOf<FacultyMember?>(null) }
    var detailedFaculty by remember { mutableStateOf<FacultyMember?>(null) }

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
        detailedFaculty = repo.fetchFacultyDetails(base)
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
                .padding(horizontal = 20.dp),
        )
        Spacer(Modifier.height(8.dp))
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            modifier = Modifier
                .horizontalScroll(rememberScrollState())
                .padding(horizontal = 20.dp),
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
            contentPadding = PaddingValues(20.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            itemsIndexed(filtered.take(80), key = { idx, f -> "${idx}_${f.id}_${f.name}" }) { _, f ->
                Surface(
                    onClick = { selectedFaculty = f },
                    shape = RoundedCornerShape(16.dp),
                    color = MaterialTheme.colorScheme.surfaceContainer,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(modifier = Modifier.padding(14.dp)) {
                        Text(f.name, style = MaterialTheme.typography.titleSmall)
                        Text(
                            listOf(f.designation, f.school, f.cabin).filter { it.isNotBlank() }.joinToString(" · "),
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                }
            }
        }
    }

    detailedFaculty?.let { f ->
        ModalBottomSheet(onDismissRequest = {
            selectedFaculty = null
            detailedFaculty = null
        }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(f.name, style = MaterialTheme.typography.titleLarge)
                if (f.designation.isNotBlank()) Text(f.designation, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.primary)
                if (f.school.isNotBlank()) Text("School: ${f.school}", style = MaterialTheme.typography.bodySmall)
                if (f.cabin.isNotBlank()) Text("Cabin: ${f.cabin}", style = MaterialTheme.typography.bodySmall)
                if (f.email.isNotBlank()) Text("Email: ${f.email}", style = MaterialTheme.typography.bodySmall)
                if (f.officeHours.isNotEmpty()) {
                    Spacer(Modifier.height(4.dp))
                    Text("OPEN HOURS", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.primary)
                    f.officeHours.forEach { oh ->
                        Text("${oh.day}: ${oh.timings}", style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
        }
    }
}

@Composable
private fun MentorContent(mentor: MentorInfo?) {
    if (mentor == null || mentor.name.isBlank()) {
        Box(Modifier.padding(20.dp)) {
            EmptyStateCard(Icons.Rounded.PersonPin, "No mentor assigned", "Mentor details are not available in VTOP yet.")
        }
        return
    }
    Surface(
        shape = RoundedCornerShape(24.dp),
        color = MaterialTheme.colorScheme.surfaceContainer,
        modifier = Modifier
            .fillMaxWidth()
            .padding(20.dp),
    ) {
        Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(mentor.name, style = MaterialTheme.typography.titleLarge)
            if (mentor.designation.isNotBlank()) Text(mentor.designation, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.primary)
            if (mentor.school.isNotBlank()) Text("School: ${mentor.school}", style = MaterialTheme.typography.bodySmall)
            if (mentor.cabin.isNotBlank()) Text("Cabin: ${mentor.cabin}", style = MaterialTheme.typography.bodySmall)
            if (mentor.email.isNotBlank()) Text("Email: ${mentor.email}", style = MaterialTheme.typography.bodySmall)
            if (mentor.phone.isNotBlank()) Text("Phone: ${mentor.phone}", style = MaterialTheme.typography.bodySmall)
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
    val colors = MaterialTheme.colorScheme
    var currentMonth by remember { mutableStateOf(YearMonth.now()) }
    var selectedDate by remember { mutableStateOf<LocalDate?>(null) }
    var filter by remember { mutableStateOf("All") }
    val expandedGroups = remember { mutableStateMapOf<String, Boolean>() }
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()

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
        contentPadding = PaddingValues(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
        modifier = Modifier.fillMaxSize(),
    ) {
        item(key = "month_grid") {
            Surface(
                shape = RoundedCornerShape(24.dp),
                color = colors.surfaceContainer,
                modifier = Modifier.fillMaxWidth(),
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
                                            if (hasExam) DotCircle(if (isToday) colors.onPrimary else lerp(colors.error, colors.errorContainer, 0.35f))
                                            if (hasHoliday) DotCircle(if (isToday) colors.onPrimary else colors.tertiary)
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
                    entry.isHoliday -> colors.tertiary
                    entry.isExamDay -> lerp(colors.error, colors.errorContainer, 0.35f)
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
                    shape = groupedItemShape(idx, entries.size),
                    color = if (isHighlighted) colors.primaryContainer.copy(alpha = 0.5f) else colors.surfaceContainer,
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
