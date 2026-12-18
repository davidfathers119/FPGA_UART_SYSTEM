Public Class LED_TEST
    Private _serialPort As IO.Ports.SerialPort
    Private _timer As System.Windows.Forms.Timer

    Public Sub New()
        InitializeComponent()
        Form2.AddReturnToSelectionButton(Me, Button1, Function() _serialPort)
    End Sub

    Public Sub New(serialPort As IO.Ports.SerialPort,
               sharedTimer As System.Windows.Forms.Timer)
        Me.New()
        _serialPort = serialPort
        _timer = sharedTimer
        LD2_0.BackColor = SystemColors.Control
        LD2_1.BackColor = SystemColors.Control
        LD2_2.BackColor = SystemColors.Control
        LD2_3.BackColor = SystemColors.Control
        LD2_4.BackColor = SystemColors.Control
        LD2_5.BackColor = SystemColors.Control
        LD2_6.BackColor = SystemColors.Control
        LD2_7.BackColor = SystemColors.Control
        TrackBar1.Value = 0
    End Sub
    Private Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click
        Form1.ReturnToConnectionForm(Me, _serialPort, _timer)
    End Sub

    Private Sub LED_TEST_Load(sender As Object, e As EventArgs) Handles MyBase.Load

    End Sub

    Private Sub LD2_7_Click(sender As Object, e As EventArgs) Handles LD2_7.Click
        If LD2_7.BackColor = SystemColors.Control Then
            LD2_7.BackColor = Color.Yellow
        Else
            LD2_7.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H17}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub LD2_6_Click(sender As Object, e As EventArgs) Handles LD2_6.Click
        If LD2_6.BackColor = SystemColors.Control Then
            LD2_6.BackColor = Color.Yellow
        Else
            LD2_6.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H16}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub LD2_5_Click(sender As Object, e As EventArgs) Handles LD2_5.Click
        If LD2_5.BackColor = SystemColors.Control Then
            LD2_5.BackColor = Color.Yellow
        Else
            LD2_5.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H15}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub LD2_4_Click(sender As Object, e As EventArgs) Handles LD2_4.Click
        If LD2_4.BackColor = SystemColors.Control Then
            LD2_4.BackColor = Color.Yellow
        Else
            LD2_4.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H14}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub LD2_3_Click(sender As Object, e As EventArgs) Handles LD2_3.Click
        If LD2_3.BackColor = SystemColors.Control Then
            LD2_3.BackColor = Color.Yellow
        Else
            LD2_3.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H13}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub LD2_2_Click(sender As Object, e As EventArgs) Handles LD2_2.Click
        If LD2_2.BackColor = SystemColors.Control Then
            LD2_2.BackColor = Color.Yellow
        Else
            LD2_2.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H12}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub LD2_1_Click(sender As Object, e As EventArgs) Handles LD2_1.Click
        If LD2_1.BackColor = SystemColors.Control Then
            LD2_1.BackColor = Color.Yellow
        Else
            LD2_1.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H11}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub LD2_0_Click(sender As Object, e As EventArgs) Handles LD2_0.Click
        If LD2_0.BackColor = SystemColors.Control Then
            LD2_0.BackColor = Color.Yellow
        Else
            LD2_0.BackColor = SystemColors.Control
        End If
        Dim testData As Byte() = {&H10}
        _serialPort.Write(testData, 0, testData.Length)
    End Sub

    Private Sub TrackBar1_Scroll(sender As Object, e As EventArgs) Handles TrackBar1.Scroll
        If TrackBar1.Value = 0 Then
            Dim testData As Byte() = {&H20}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 1 Then
            Dim testData As Byte() = {&H21}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 2 Then
            Dim testData As Byte() = {&H22}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 3 Then
            Dim testData As Byte() = {&H23}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 4 Then
            Dim testData As Byte() = {&H24}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 5 Then
            Dim testData As Byte() = {&H25}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 6 Then
            Dim testData As Byte() = {&H26}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 7 Then
            Dim testData As Byte() = {&H27}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 8 Then
            Dim testData As Byte() = {&H28}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 9 Then
            Dim testData As Byte() = {&H29}
            _serialPort.Write(testData, 0, testData.Length)
        ElseIf TrackBar1.Value = 10 Then
            Dim testData As Byte() = {&H30}
            _serialPort.Write(testData, 0, testData.Length)
        End If
    End Sub

    Private Sub Button2_Click(sender As Object, e As EventArgs) Handles Button2.Click
        Dim testData As Byte() = {&H2A}
        _serialPort.Write(testData, 0, testData.Length)
        If Button2.Text = "→" Then
            Button2.Text = "←"
        Else
            Button2.Text = "→"
        End If
    End Sub
End Class