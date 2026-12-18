<Global.Microsoft.VisualBasic.CompilerServices.DesignerGenerated()> _
Partial Class CPU_monitor
    Inherits System.Windows.Forms.Form

    'Form 覆寫 Dispose 以清除元件清單。
    <System.Diagnostics.DebuggerNonUserCode()> _
    Protected Overrides Sub Dispose(ByVal disposing As Boolean)
        Try
            If disposing AndAlso components IsNot Nothing Then
                components.Dispose()
            End If
        Finally
            MyBase.Dispose(disposing)
        End Try
    End Sub

    '為 Windows Form 設計工具的必要項
    Private components As System.ComponentModel.IContainer

    '注意: 以下為 Windows Form 設計工具所需的程序
    '可以使用 Windows Form 設計工具進行修改。
    '請勿使用程式碼編輯器進行修改。
    <System.Diagnostics.DebuggerStepThrough()> _
    Private Sub InitializeComponent()
        Me.Button1 = New System.Windows.Forms.Button()
        Me.ListBoxCpu = New System.Windows.Forms.ListBox()
        Me.SuspendLayout()
        '
        'Button1
        '
        Me.Button1.Location = New System.Drawing.Point(304, 156)
        Me.Button1.Name = "Button1"
        Me.Button1.Size = New System.Drawing.Size(75, 23)
        Me.Button1.TabIndex = 0
        Me.Button1.Text = "中斷連線"
        Me.Button1.UseVisualStyleBackColor = True
        '
        'ListBoxCpu
        '
        Me.ListBoxCpu.FormattingEnabled = True
        Me.ListBoxCpu.ItemHeight = 12
        Me.ListBoxCpu.Location = New System.Drawing.Point(48, 38)
        Me.ListBoxCpu.Name = "ListBoxCpu"
        Me.ListBoxCpu.Size = New System.Drawing.Size(330, 88)
        Me.ListBoxCpu.TabIndex = 1
        '
        'CPU_monitor
        '
        Me.AutoScaleDimensions = New System.Drawing.SizeF(6.0!, 12.0!)
        Me.AutoScaleMode = System.Windows.Forms.AutoScaleMode.Font
        Me.ClientSize = New System.Drawing.Size(423, 237)
        Me.Controls.Add(Me.ListBoxCpu)
        Me.Controls.Add(Me.Button1)
        Me.Name = "CPU_monitor"
        Me.Text = "CPU_monitor"
        Me.ResumeLayout(False)

    End Sub

    Friend WithEvents Button1 As Button
    Friend WithEvents ListBoxCpu As ListBox
End Class
