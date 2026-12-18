Imports System.IO.Ports
Imports System.Windows.Forms.VisualStyles.VisualStyleElement

Public Class SEG_TEST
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
    End Sub
    Private Sub SEG_TEST_Load(sender As Object, e As EventArgs) Handles MyBase.Load
        TextBox1.MaxLength = 4
        TextBox1.CharacterCasing = CharacterCasing.Upper
    End Sub

    Private Sub TextBox1_KeyPress(sender As Object, e As KeyPressEventArgs) Handles TextBox1.KeyPress
        If Not Char.IsControl(e.KeyChar) AndAlso Not Uri.IsHexDigit(e.KeyChar) Then
            e.Handled = True
        End If
    End Sub

    Private Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click
        Form1.ReturnToConnectionForm(Me, _serialPort, _timer)
    End Sub

    Private Sub Button2_Click(sender As Object, e As EventArgs) Handles Button2.Click
        If Not System.Text.RegularExpressions.Regex.IsMatch(
        TextBox1.Text, "\A[0-9A-Fa-f]{4}\z") Then
            MessageBox.Show("請輸入 4 位十六進位數字（0–9、A–F）。")
            Return
        End If

        If _serialPort Is Nothing OrElse Not _serialPort.IsOpen Then
            MessageBox.Show("序列埠尚未連線。")
            Return
        End If

        Try
            Dim data As Byte() = System.Text.Encoding.ASCII.GetBytes(TextBox1.Text.ToUpperInvariant())
            _serialPort.Write(data, 0, data.Length)
        Catch ex As Exception
            MessageBox.Show("傳送失敗：" & ex.Message)
        End Try
    End Sub

    Private Sub SendCommand(command As Byte)
        If _serialPort Is Nothing OrElse Not _serialPort.IsOpen Then
            MessageBox.Show("序列埠尚未連線。")
            Return
        End If

        Try
            _serialPort.Write(New Byte() {command}, 0, 1)
        Catch ex As Exception
            MessageBox.Show("傳送失敗：" & ex.Message)
        End Try
    End Sub

    Private Sub Button3_Click(sender As Object, e As EventArgs) Handles Button3.Click
        SendCommand(&HA1) ' 流水
    End Sub

    Private Sub Button4_Click(sender As Object, e As EventArgs) Handles Button4.Click
        SendCommand(&HA2) ' 倒計時
    End Sub
End Class