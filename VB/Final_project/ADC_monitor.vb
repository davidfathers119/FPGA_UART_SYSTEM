Imports System.Globalization
Imports System.IO
Imports System.IO.Ports

Public Class ADC_monitor
    Private _serialPort As IO.Ports.SerialPort
    Private _timer As System.Windows.Forms.Timer
    Private ReadOnly adcTimer As New System.Windows.Forms.Timer()
    Private ReadOnly elapsed As Stopwatch = Stopwatch.StartNew()
    Private lastFrameTime As Long = -1
    Private frame As String = Nothing

    Public Sub New(serialPort As IO.Ports.SerialPort,
               sharedTimer As System.Windows.Forms.Timer)
        InitializeComponent()
        _serialPort = serialPort
        _timer = sharedTimer
        Form2.AddReturnToSelectionButton(Me, Button1, Function() _serialPort)
    End Sub

    Private Sub ADC_monitor_Load(sender As Object, e As EventArgs) Handles MyBase.Load
        Label1.BackColor = Color.Transparent
        ShowUnavailable("等待 ADC 資料...")
        Try
            If _serialPort Is Nothing OrElse Not _serialPort.IsOpen Then
                ShowUnavailable("序列埠尚未連線。")
                Return
            End If
            _serialPort.DiscardInBuffer()
            adcTimer.Interval = 100
            AddHandler adcTimer.Tick, AddressOf ReadAdcData
            adcTimer.Start()
        Catch ex As IOException
            ShowUnavailable("讀取 ADC 失敗：" & ex.Message)
        Catch ex As InvalidOperationException
            ShowUnavailable("讀取 ADC 失敗：" & ex.Message)
        Catch ex As UnauthorizedAccessException
            ShowUnavailable("讀取 ADC 失敗：" & ex.Message)
        End Try
    End Sub

    Private Sub ReadAdcData(sender As Object, e As EventArgs)
        Try
            If Not _serialPort.IsOpen Then
                adcTimer.Stop()
                ShowUnavailable("序列埠已中斷。")
                Return
            End If
            Dim available = Math.Min(_serialPort.BytesToRead, 1024)
            If available > 0 Then
                Dim data(available - 1) As Byte
                Dim count = _serialPort.Read(data, 0, data.Length)
                For i = 0 To count - 1
                    ProcessByte(data(i))
                Next
            End If
            If lastFrameTime < 0 OrElse elapsed.ElapsedMilliseconds - lastFrameTime >= 2000 Then
                ShowUnavailable("未收到有效的 ADC 資料。")
            End If
        Catch ex As IOException
            adcTimer.Stop()
            ShowUnavailable("讀取 ADC 失敗：" & ex.Message)
        Catch ex As InvalidOperationException
            adcTimer.Stop()
            ShowUnavailable("讀取 ADC 失敗：" & ex.Message)
        Catch ex As UnauthorizedAccessException
            adcTimer.Stop()
            ShowUnavailable("讀取 ADC 失敗：" & ex.Message)
        Catch ex As TimeoutException
            adcTimer.Stop()
            ShowUnavailable("讀取 ADC 逾時：" & ex.Message)
        End Try
    End Sub

    Private Sub ProcessByte(value As Byte)
        If value = AscW("@"c) Then
            frame = "@"
        ElseIf frame IsNot Nothing Then
            frame &= ChrW(value)
            If value = AscW("#"c) Then
                Dim sample As Integer
                If TryParseFrame(frame, sample) Then
                    lastFrameTime = elapsed.ElapsedMilliseconds
                    Label1.Text = String.Format("ADC：{0} / 4095  ({1:F1}%)", sample, sample * 100.0 / 4095)
                    Me.BackColor = ColorForSample(sample)
                Else
                    lastFrameTime = -1
                    ShowUnavailable("ADC 資料錯誤，等待有效資料。")
                End If
                frame = Nothing
            ElseIf frame.Length >= 7 Then
                frame = Nothing
                lastFrameTime = -1
                ShowUnavailable("ADC 資料格式錯誤，等待有效資料。")
            End If
        End If
    End Sub

    Friend Shared Function TryParseFrame(text As String, ByRef sample As Integer) As Boolean
        If text Is Nothing OrElse text.Length <> 7 OrElse text(0) <> "@"c OrElse text(6) <> "#"c Then Return False
        For i = 1 To 5
            Dim ch = text(i)
            If Not ((ch >= "0"c AndAlso ch <= "9"c) OrElse (ch >= "A"c AndAlso ch <= "F"c)) Then Return False
        Next
        Dim checksum = AscW(text(1)) Xor AscW(text(2)) Xor AscW(text(3))
        If checksum <> Integer.Parse(text.Substring(4, 2), NumberStyles.HexNumber, CultureInfo.InvariantCulture) Then Return False
        sample = Integer.Parse(text.Substring(1, 3), NumberStyles.HexNumber, CultureInfo.InvariantCulture)
        Return True
    End Function

    Friend Shared Function ColorForSample(sample As Integer) As Color
        Dim greenBlue = 255 - ((sample * 255 + 2047) \ 4095)
        Return Color.FromArgb(255, greenBlue, greenBlue)
    End Function

    Private Sub ShowUnavailable(message As String)
        Label1.Text = message
        Me.BackColor = SystemColors.Control
    End Sub

    Private Sub ADC_monitor_FormClosed(sender As Object, e As FormClosedEventArgs) Handles MyBase.FormClosed
        adcTimer.Stop()
        adcTimer.Dispose()
    End Sub

    Private Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click
        Form1.ReturnToConnectionForm(Me, _serialPort, _timer)
    End Sub
End Class