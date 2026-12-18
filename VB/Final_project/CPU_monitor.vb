Imports LibreHardwareMonitor.Hardware
Imports System.Collections.Concurrent
Imports System.Management
Imports System.Threading
Imports System.Globalization
Imports System.Text

Public Class CPU_monitor
    Private cpuTimer As New System.Windows.Forms.Timer()
    Private _serialPort As IO.Ports.SerialPort
    Private _timer As System.Windows.Forms.Timer
    Private isClosing As Boolean
    Private monitorCancellation As New CancellationTokenSource()
    Private monitorTask As Task
    Private snapshots As New ConcurrentQueue(Of CpuSnapshot)()

    Private Sub StartCpuMonitor()
        DisplaySnapshot(New CpuSnapshot With {.LoadText = "讀取中...", .TemperatureText = "讀取中..."})
        Dim pendingSnapshots = snapshots
        Dim token = monitorCancellation.Token
        monitorTask = Task.Run(Sub() RunCpuMonitor(pendingSnapshots, token))
        cpuTimer.Interval = 100
        AddHandler cpuTimer.Tick, AddressOf UpdateCpuInfo
        cpuTimer.Start()
    End Sub

    Private Class CpuSnapshot
        Public Property LoadText As String = "無資料"
        Public Property TemperatureText As String = "無資料"
        Public Property LoadValue As Double?
        Public Property TemperatureValue As Double?
        Public Property Metrics As WindowsMetrics = New WindowsMetrics()
        Public Property Status As String
        Public Property Failure As Exception
    End Class

    Private Class WindowsMetrics
        Public Property SpeedGHz As Double?
        Public Property Processes As ULong?
        Public Property Threads As ULong?
        Public Property HandleCount As ULong?
        Public Property UptimeSeconds As ULong?
    End Class

    Private Shared Sub ReadManagementRows(queryText As String, token As CancellationToken,
                                          readRow As Action(Of ManagementObject))
        token.ThrowIfCancellationRequested()
        Dim options As New EnumerationOptions With {
            .Rewindable = False,
            .ReturnImmediately = True,
            .Timeout = TimeSpan.FromSeconds(2)
        }
        Using query As New ManagementObjectSearcher(New ManagementScope(), New ObjectQuery(queryText), options)
            Using rows = query.Get()
                ' Forward-only enumeration avoids cloned COM enumerators sharing an RCW.
                Using enumerator = rows.GetEnumerator()
                    Do
                        token.ThrowIfCancellationRequested()
                        If Not enumerator.MoveNext() Then Exit Do
                        Using row = DirectCast(enumerator.Current, ManagementObject)
                            token.ThrowIfCancellationRequested()
                            readRow(row)
                        End Using
                    Loop
                End Using
            End Using
        End Using
    End Sub

    Private Shared Function ReadWindowsMetrics(token As CancellationToken) As WindowsMetrics
        Dim result As New WindowsMetrics()
        ReadManagementRows("SELECT ProcessorFrequency, PercentProcessorPerformance FROM Win32_PerfFormattedData_Counters_ProcessorInformation WHERE Name = '_Total'", token,
            Sub(row)
                If row("ProcessorFrequency") IsNot Nothing AndAlso row("PercentProcessorPerformance") IsNot Nothing Then
                    Dim baseMHz = Convert.ToDouble(row("ProcessorFrequency"))
                    Dim performance = Convert.ToDouble(row("PercentProcessorPerformance"))
                    If baseMHz > 0 Then result.SpeedGHz = baseMHz * performance / 100000.0
                End If
            End Sub)
        ReadManagementRows("SELECT Processes, Threads, SystemUpTime FROM Win32_PerfFormattedData_PerfOS_System", token,
            Sub(row)
                If row("Processes") IsNot Nothing Then result.Processes = Convert.ToUInt64(row("Processes"))
                If row("Threads") IsNot Nothing Then result.Threads = Convert.ToUInt64(row("Threads"))
                If row("SystemUpTime") IsNot Nothing Then result.UptimeSeconds = Convert.ToUInt64(row("SystemUpTime"))
            End Sub)
        ReadManagementRows("SELECT HandleCount FROM Win32_PerfFormattedData_PerfProc_Process WHERE Name = '_Total'", token,
            Sub(row)
                If row("HandleCount") IsNot Nothing Then result.HandleCount = Convert.ToUInt64(row("HandleCount"))
            End Sub)
        Return result
    End Function

    Private Shared Function ReadCpuSnapshot(computer As Computer) As CpuSnapshot
        Dim result As New CpuSnapshot()
        Dim cpu = computer.Hardware.FirstOrDefault(Function(hardware) hardware.HardwareType = HardwareType.Cpu)
        If cpu Is Nothing Then Return result

        cpu.Update()
        Dim sensors = cpu.Sensors.Where(
            Function(sensor) sensor.Value.HasValue AndAlso
                Not Single.IsNaN(sensor.Value.Value) AndAlso
                Not Single.IsInfinity(sensor.Value.Value)).ToArray()
        Dim totalLoad = sensors.FirstOrDefault(
            Function(sensor) sensor.SensorType = SensorType.Load AndAlso sensor.Name = "CPU Total")
        If totalLoad IsNot Nothing Then
            result.LoadValue = CDbl(totalLoad.Value.Value)
            result.LoadText = totalLoad.Value.Value.ToString("F1") & " %"
        End If

        Dim packageTemperature = sensors.FirstOrDefault(
            Function(sensor) sensor.SensorType = SensorType.Temperature AndAlso sensor.Name = "CPU Package")
        If packageTemperature IsNot Nothing Then
            result.TemperatureValue = CDbl(packageTemperature.Value.Value)
            result.TemperatureText = packageTemperature.Value.Value.ToString("F1") & " °C（Package）"
        Else
            Dim coreTemperatures = sensors.Where(
                Function(sensor) sensor.SensorType = SensorType.Temperature AndAlso
                    (sensor.Name.StartsWith("CPU Core", StringComparison.Ordinal) OrElse
                     sensor.Name.StartsWith("P-Core #", StringComparison.Ordinal) OrElse
                     sensor.Name.StartsWith("E-Core #", StringComparison.Ordinal)) AndAlso
                    Not sensor.Name.Contains("Distance to TjMax")).ToArray()
            If coreTemperatures.Length > 0 Then
                result.TemperatureValue = CDbl(coreTemperatures.Max(Function(sensor) sensor.Value.Value))
                result.TemperatureText = coreTemperatures.Max(
                    Function(sensor) sensor.Value.Value).ToString("F1") & " °C（最高核心）"
            End If
        End If
        Return result
    End Function

    Private Shared Sub CollectCpuSamples(pendingSnapshots As ConcurrentQueue(Of CpuSnapshot), token As CancellationToken,
                                         readCpu As Func(Of CpuSnapshot), readWindows As Func(Of CancellationToken, WindowsMetrics))
        Dim previousMetrics As New WindowsMetrics()
        Dim previousStatus As String = Nothing
        Do
            token.ThrowIfCancellationRequested()
            Dim snapshot = readCpu()
            snapshot.Metrics = previousMetrics
            snapshot.Status = previousStatus
            pendingSnapshots.Enqueue(snapshot)
            Try
                previousMetrics = readWindows(token)
                previousStatus = Nothing
            Catch ex As ManagementException When ex.ErrorCode = ManagementStatus.Timedout
                token.ThrowIfCancellationRequested()
                Trace.TraceWarning("WMI 資料讀取逾時，將重新嘗試：{0}", ex)
                previousMetrics = New WindowsMetrics()
                previousStatus = "Windows 資料讀取逾時，正在重新嘗試。"
            End Try
            pendingSnapshots.Enqueue(New CpuSnapshot With {
                .LoadText = snapshot.LoadText,
                .TemperatureText = snapshot.TemperatureText,
                .LoadValue = snapshot.LoadValue,
                .TemperatureValue = snapshot.TemperatureValue,
                .Metrics = previousMetrics,
                .Status = previousStatus
            })
        Loop Until token.WaitHandle.WaitOne(1000)
    End Sub

    Private Shared Sub RunCpuMonitor(pendingSnapshots As ConcurrentQueue(Of CpuSnapshot), token As CancellationToken)
        Try
            Dim computer As New Computer With {.IsCpuEnabled = True}
            Try
                token.ThrowIfCancellationRequested()
                computer.Open()
                CollectCpuSamples(pendingSnapshots, token, Function() ReadCpuSnapshot(computer), AddressOf ReadWindowsMetrics)
            Finally
                ' Only the worker closes hardware; the UI never releases resources in use.
                computer.Close()
            End Try
        Catch ex As OperationCanceledException When token.IsCancellationRequested
            ' Closing the form requests cooperative cancellation, not a forced COM release.
        Catch ex As Exception
            Trace.TraceError("讀取 CPU 資料失敗：{0}", ex)
            pendingSnapshots.Enqueue(New CpuSnapshot With {.Failure = ex})
        End Try
    End Sub

    Private Sub UpdateCpuInfo(sender As Object, e As EventArgs)
        If isClosing Then Return
        Dim snapshot As CpuSnapshot = Nothing
        Dim latest As CpuSnapshot = Nothing
        Dim failure As Exception = Nothing
        While snapshots.TryDequeue(snapshot)
            If snapshot.Failure IsNot Nothing Then
                failure = snapshot.Failure
            Else
                latest = snapshot
            End If
        End While
        If latest IsNot Nothing Then
            DisplaySnapshot(latest)
            SendSnapshot(latest)
        End If
        If failure IsNot Nothing Then
            cpuTimer.Stop()
            SendSnapshot(New CpuSnapshot())
            ListBoxCpu.Items.Add("讀取 CPU 資料失敗：" & failure.Message)
            MessageBox.Show(Me, "讀取 CPU 資料失敗：" & failure.Message)
        End If
    End Sub

    Private Shared Function FormatScaled(value As Double?, scale As Integer) As String
        If Not value.HasValue OrElse Double.IsNaN(value.Value) OrElse
           Double.IsInfinity(value.Value) OrElse value.Value < 0 Then Return "-------"
        Dim scaled = Math.Round(value.Value * scale, MidpointRounding.AwayFromZero)
        If scaled > 9999999 Then Return "-------"
        Return CLng(scaled).ToString("D7", CultureInfo.InvariantCulture)
    End Function

    Private Shared Function FormatCount(value As ULong?) As String
        If Not value.HasValue OrElse value.Value > 9999999UL Then Return "-------"
        Return value.Value.ToString("D7", CultureInfo.InvariantCulture)
    End Function

    Private Shared Function FormatUptime(value As ULong?) As String
        If Not value.HasValue OrElse value.Value >= 10UL * 24UL * 60UL * 60UL Then Return "-------"
        Dim seconds = value.Value
        Return String.Format(CultureInfo.InvariantCulture, "{0}{1:00}{2:00}{3:00}",
            seconds \ 86400UL, (seconds \ 3600UL) Mod 24UL,
            (seconds \ 60UL) Mod 60UL, seconds Mod 60UL)
    End Function

    Private Shared Function BuildCpuFrame(snapshot As CpuSnapshot) As Byte()
        Dim metrics = snapshot.Metrics
        Dim payload = FormatScaled(snapshot.LoadValue, 10) &
                      FormatScaled(metrics.SpeedGHz, 100) &
                      FormatScaled(snapshot.TemperatureValue, 10) &
                      FormatCount(metrics.Processes) &
                      FormatCount(metrics.Threads) &
                      FormatCount(metrics.HandleCount) &
                      FormatUptime(metrics.UptimeSeconds)
        Dim checksum As Byte = 0
        For Each b As Byte In Encoding.ASCII.GetBytes(payload)
            checksum = CByte(checksum Xor b)
        Next
        Return Encoding.ASCII.GetBytes("@" & payload & checksum.ToString("X2", CultureInfo.InvariantCulture) & "#")
    End Function

    Private Sub SendSnapshot(snapshot As CpuSnapshot)
        If isClosing Then Return
        Try
            If _serialPort Is Nothing OrElse Not _serialPort.IsOpen Then
                Throw New InvalidOperationException("序列埠尚未連線。")
            End If
            Dim frame = BuildCpuFrame(snapshot)
            Dim previousTimeout = _serialPort.WriteTimeout
            Try
                _serialPort.WriteTimeout = 1000
                _serialPort.Write(frame, 0, frame.Length)
            Finally
                _serialPort.WriteTimeout = previousTimeout
            End Try
        Catch ex As Exception When TypeOf ex Is IO.IOException OrElse
                                    TypeOf ex Is TimeoutException OrElse
                                    TypeOf ex Is InvalidOperationException OrElse
                                    TypeOf ex Is UnauthorizedAccessException
            cpuTimer.Stop()
            monitorCancellation.Cancel()
            Trace.TraceError("傳送 CPU 資料失敗：{0}", ex)
            MessageBox.Show(Me, "傳送 CPU 資料失敗，已停止更新：" & ex.Message)
        End Try
    End Sub

    Private Sub DisplaySnapshot(snapshot As CpuSnapshot)
        Dim metrics = snapshot.Metrics
        Dim speedText As String = "無資料"
        If metrics.SpeedGHz.HasValue Then speedText = metrics.SpeedGHz.Value.ToString("F2") & " GHz（估算）"
        Dim uptimeText As String = "無資料"
        If metrics.UptimeSeconds.HasValue Then
            Dim uptime = TimeSpan.FromSeconds(CDbl(metrics.UptimeSeconds.Value))
            uptimeText = String.Format("{0}:{1:00}:{2:00}:{3:00}", CInt(Math.Floor(uptime.TotalDays)), uptime.Hours, uptime.Minutes, uptime.Seconds)
        End If
        ListBoxCpu.BeginUpdate()
        Try
            ListBoxCpu.Items.Clear()
            If Not String.IsNullOrEmpty(snapshot.Status) Then ListBoxCpu.Items.Add(snapshot.Status)
            ListBoxCpu.Items.Add("CPU 使用率：" & snapshot.LoadText)
            ListBoxCpu.Items.Add("CPU 速度：" & speedText)
            ListBoxCpu.Items.Add("CPU 溫度：" & snapshot.TemperatureText)
            ListBoxCpu.Items.Add("處理程序：" & If(metrics.Processes.HasValue, metrics.Processes.ToString(), "無資料"))
            ListBoxCpu.Items.Add("執行緒：" & If(metrics.Threads.HasValue, metrics.Threads.ToString(), "無資料"))
            ListBoxCpu.Items.Add("控制代碼：" & If(metrics.HandleCount.HasValue, metrics.HandleCount.ToString(), "無資料"))
            ListBoxCpu.Items.Add("運作時間：" & uptimeText)
        Finally
            ListBoxCpu.EndUpdate()
        End Try
    End Sub

    Private Sub StopCpuMonitor(sender As Object, e As EventArgs) Handles Me.FormClosed, Me.Disposed
        If isClosing Then Return
        isClosing = True
        cpuTimer.Stop()
        RemoveHandler cpuTimer.Tick, AddressOf UpdateCpuInfo
        cpuTimer.Dispose()
        monitorCancellation.Cancel()
        Dim cancellation = monitorCancellation
        If monitorTask Is Nothing Then
            cancellation.Dispose()
        Else
            monitorTask.ContinueWith(Sub(completed) cancellation.Dispose(), TaskScheduler.Default)
        End If
    End Sub
    Public Sub New()
        InitializeComponent()
        Form2.AddReturnToSelectionButton(Me, Button1, Function() _serialPort)
    End Sub

    Public Sub New(serialPort As IO.Ports.SerialPort,
               sharedTimer As System.Windows.Forms.Timer)
        Me.New()
        _serialPort = serialPort
        _timer = sharedTimer
    End Sub

    Private Sub CPU_monitor_Load(sender As Object, e As EventArgs) Handles MyBase.Load
        StartCpuMonitor()
    End Sub

    Private Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click
        Form1.ReturnToConnectionForm(Me, _serialPort, _timer)
    End Sub
End Class

