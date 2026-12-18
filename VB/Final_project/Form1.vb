Public Class Form1
    Private Sub Form1_Load(sender As Object, e As EventArgs) Handles MyBase.Load

    End Sub


    Private Sub Button1_Click(sender As Object, e As EventArgs) Handles Button1.Click
        Try
            SerialPort1.PortName = ComboBox1.Text
            SerialPort1.BaudRate = Integer.Parse(ComboBox2.Text)

            If Not SerialPort1.IsOpen Then
                SerialPort1.Open()
            End If

            Try
                Timer1.Start()

                MessageBox.Show("連線成功")
                Me.Hide()

                Using nextForm As New Form2(SerialPort1, Timer1)
                    nextForm.ShowDialog(Me)
                End Using
            Finally
                Timer1.Stop()

                If SerialPort1.IsOpen Then
                    SerialPort1.Close()
                End If
            End Try

        Catch ex As Exception
            MessageBox.Show("串列埠操作失敗：" & ex.Message)
        Finally
            Me.Show()
            Me.Activate()
        End Try
    End Sub

    Friend Shared Sub ReturnToConnectionForm(currentForm As Form,
                                            serialPort As IO.Ports.SerialPort,
                                            sharedTimer As System.Windows.Forms.Timer)
        Dim connectionForm As Form = currentForm.Owner
        While connectionForm IsNot Nothing AndAlso Not TypeOf connectionForm Is Form1
            connectionForm = connectionForm.Owner
        End While

        If connectionForm Is Nothing Then
            MessageBox.Show("無法返回連線視窗：找不到原本的 Form1。")
            Return
        End If

        Try
            sharedTimer.Stop()
            If serialPort.IsOpen Then
                Dim idleCommand As Byte() = {&H00}
                serialPort.Write(idleCommand, 0, idleCommand.Length)
                serialPort.Close()
            End If
        Catch ex As System.IO.IOException
            MessageBox.Show("中斷連線失敗：" & ex.Message)
            Return
        Catch ex As TimeoutException
            MessageBox.Show("傳送返回 IDLE 指令逾時：" & ex.Message)
            Return
        End Try

        ' Form1 becomes usable only after the nested ShowDialog calls have returned.
        currentForm.DialogResult = DialogResult.Abort
    End Sub

    Private Sub ComboBox2_SelectedIndexChanged(sender As Object, e As EventArgs) Handles ComboBox2.SelectedIndexChanged

    End Sub
End Class
