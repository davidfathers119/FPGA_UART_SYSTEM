Imports System.IO.Ports

Public Class Form2
    Private _serialPort As IO.Ports.SerialPort
    Private _timer As System.Windows.Forms.Timer
    Friend Const ReturnToSelectionCommand As Byte = &HF0

    Friend Shared Sub AddReturnToSelectionButton(currentForm As Form, disconnectButton As Button,
                                                 getSerialPort As Func(Of SerialPort))
        Dim bottom = currentForm.Controls.Cast(Of Control)().Max(Function(control) control.Bottom)
        Dim returnButton As New Button With {
            .Name = "ButtonReturnToSelection",
            .Text = "返回選擇",
            .Size = New Size(90, 25),
            .Location = New Point(Math.Max(8, disconnectButton.Right - 90), bottom + 8),
            .TabIndex = currentForm.Controls.Cast(Of Control)().Max(Function(control) control.TabIndex) + 1
        }
        currentForm.ClientSize = New Size(currentForm.ClientSize.Width,
            Math.Max(currentForm.ClientSize.Height, returnButton.Bottom + 12))
        currentForm.Controls.Add(returnButton)
        AddHandler returnButton.Click, Sub(sender, e) currentForm.Close()

        Dim sending As Boolean
        AddHandler currentForm.FormClosing,
            Sub(sender, e)
                If e.Cancel OrElse currentForm.DialogResult = DialogResult.Abort Then Return
                If sending Then
                    e.Cancel = True
                    Return
                End If
                If Not TypeOf currentForm.Owner Is Form2 Then
                    e.Cancel = True
                    MessageBox.Show(currentForm, "無法返回選擇：找不到原本的 Form2。")
                    Return
                End If
                Dim serialPort = getSerialPort()
                If serialPort Is Nothing OrElse Not serialPort.IsOpen Then
                    e.Cancel = True
                    MessageBox.Show(currentForm, "無法返回選擇：序列埠尚未連線。")
                    Return
                End If

                sending = True
                Dim previousTimeout = serialPort.WriteTimeout
                Try
                    serialPort.WriteTimeout = 1000
                    serialPort.Write(New Byte() {ReturnToSelectionCommand}, 0, 1)
                Catch ex As IO.IOException
                    e.Cancel = True
                    MessageBox.Show(currentForm, "傳送返回選擇指令失敗：" & ex.Message)
                Catch ex As TimeoutException
                    e.Cancel = True
                    MessageBox.Show(currentForm, "傳送返回選擇指令逾時：" & ex.Message)
                Catch ex As InvalidOperationException
                    e.Cancel = True
                    MessageBox.Show(currentForm, "傳送返回選擇指令失敗：" & ex.Message)
                Finally
                    serialPort.WriteTimeout = previousTimeout
                    sending = False
                End Try
            End Sub
    End Sub

    Public Sub New()
        InitializeComponent()
    End Sub

    Public Sub New(serialPort As IO.Ports.SerialPort,
               sharedTimer As System.Windows.Forms.Timer)
        Me.New()
        _serialPort = serialPort
        _timer = sharedTimer
    End Sub
    Private Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click
        Form1.ReturnToConnectionForm(Me, _serialPort, _timer)
    End Sub

    Private Sub Button2_Click(sender As Object, e As EventArgs) Handles Button2.Click
        If ComboBox1.Text = "LED_TEST" Then
            Dim testData As Byte() = {&H1}
            _serialPort.Write(testData, 0, testData.Length)
            Me.Hide()
            Using nextForm As New LED_TEST(_serialPort, _timer)
                If nextForm.ShowDialog(Me) = DialogResult.Abort Then
                    Me.DialogResult = DialogResult.Abort
                    Return
                End If
            End Using
        ElseIf ComboBox1.Text = "SEG_TEST" Then
            Dim testData As Byte() = {&H2}
            _serialPort.Write(testData, 0, testData.Length)
            Me.Hide()
            Using nextForm As New SEG_TEST(_serialPort, _timer)
                If nextForm.ShowDialog(Me) = DialogResult.Abort Then
                    Me.DialogResult = DialogResult.Abort
                    Return
                End If
            End Using
        ElseIf ComboBox1.Text = "CPU_monitor" Then
            Dim testData As Byte() = {&H4}
            _serialPort.Write(testData, 0, testData.Length)
            Me.Hide()
            Using nextForm As New CPU_monitor(_serialPort, _timer)
                If nextForm.ShowDialog(Me) = DialogResult.Abort Then
                    Me.DialogResult = DialogResult.Abort
                    Return
                End If
            End Using
        ElseIf ComboBox1.Text = "ADC_monitor" Then
            Dim testData As Byte() = {&H5}
            _serialPort.Write(testData, 0, testData.Length)
            Me.Hide()
            Using nextForm As New ADC_monitor(_serialPort, _timer)
                If nextForm.ShowDialog(Me) = DialogResult.Abort Then
                    Me.DialogResult = DialogResult.Abort
                    Return
                End If
            End Using
        ElseIf ComboBox1.Text = "Game1" Then
            Dim testData As Byte() = {&H6}
            _serialPort.Write(testData, 0, testData.Length)
            Me.Hide()
            Using nextForm As New Game1(_serialPort, _timer)
                If nextForm.ShowDialog(Me) = DialogResult.Abort Then
                    Me.DialogResult = DialogResult.Abort
                    Return
                End If
            End Using
        ElseIf ComboBox1.Text = "Game2" Then
            Dim testData As Byte() = {&H7}
            _serialPort.Write(testData, 0, testData.Length)
            Me.Hide()
            Using nextForm As New Game2(_serialPort, _timer)
                If nextForm.ShowDialog(Me) = DialogResult.Abort Then
                    Me.DialogResult = DialogResult.Abort
                    Return
                End If
            End Using
        Else
            MessageBox.Show("請選擇一個測試項目。")
        End If

        Me.Show()
        Me.Activate()
    End Sub

    Private Sub ComboBox1_SelectedIndexChanged(sender As Object, e As EventArgs) Handles ComboBox1.SelectedIndexChanged

    End Sub

    Private Sub Form2_Load(sender As Object, e As EventArgs) Handles MyBase.Load

    End Sub
End Class