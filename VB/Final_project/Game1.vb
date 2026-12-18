Public Class Game1
    Private _serialPort As IO.Ports.SerialPort
    Private _timer As System.Windows.Forms.Timer

    Public Sub New(serialPort As IO.Ports.SerialPort,
               sharedTimer As System.Windows.Forms.Timer)
        InitializeComponent()
        _serialPort = serialPort
        _timer = sharedTimer
        Form2.AddReturnToSelectionButton(Me, Button1, Function() _serialPort)
    End Sub

    Private Sub Game1_Load(sender As Object, e As EventArgs) Handles MyBase.Load

    End Sub

    Private Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click
        Form1.ReturnToConnectionForm(Me, _serialPort, _timer)
    End Sub
End Class