<Global.Microsoft.VisualBasic.CompilerServices.DesignerGenerated()> _
Partial Class LED_TEST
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
        Me.LD2_0 = New System.Windows.Forms.Button()
        Me.LD2_1 = New System.Windows.Forms.Button()
        Me.LD2_2 = New System.Windows.Forms.Button()
        Me.LD2_3 = New System.Windows.Forms.Button()
        Me.LD2_4 = New System.Windows.Forms.Button()
        Me.LD2_5 = New System.Windows.Forms.Button()
        Me.LD2_6 = New System.Windows.Forms.Button()
        Me.LD2_7 = New System.Windows.Forms.Button()
        Me.TrackBar1 = New System.Windows.Forms.TrackBar()
        Me.Button2 = New System.Windows.Forms.Button()
        CType(Me.TrackBar1, System.ComponentModel.ISupportInitialize).BeginInit()
        Me.SuspendLayout()
        '
        'Button1
        '
        Me.Button1.Location = New System.Drawing.Point(232, 81)
        Me.Button1.Name = "Button1"
        Me.Button1.Size = New System.Drawing.Size(62, 25)
        Me.Button1.TabIndex = 1
        Me.Button1.Text = "中斷連線"
        Me.Button1.UseVisualStyleBackColor = True
        '
        'LD2_0
        '
        Me.LD2_0.Location = New System.Drawing.Point(13, 86)
        Me.LD2_0.Name = "LD2_0"
        Me.LD2_0.Size = New System.Drawing.Size(18, 23)
        Me.LD2_0.TabIndex = 2
        Me.LD2_0.UseVisualStyleBackColor = True
        '
        'LD2_1
        '
        Me.LD2_1.Location = New System.Drawing.Point(37, 86)
        Me.LD2_1.Name = "LD2_1"
        Me.LD2_1.Size = New System.Drawing.Size(18, 23)
        Me.LD2_1.TabIndex = 3
        Me.LD2_1.UseVisualStyleBackColor = True
        '
        'LD2_2
        '
        Me.LD2_2.Location = New System.Drawing.Point(61, 86)
        Me.LD2_2.Name = "LD2_2"
        Me.LD2_2.Size = New System.Drawing.Size(18, 23)
        Me.LD2_2.TabIndex = 4
        Me.LD2_2.UseVisualStyleBackColor = True
        '
        'LD2_3
        '
        Me.LD2_3.Location = New System.Drawing.Point(85, 86)
        Me.LD2_3.Name = "LD2_3"
        Me.LD2_3.Size = New System.Drawing.Size(18, 23)
        Me.LD2_3.TabIndex = 5
        Me.LD2_3.UseVisualStyleBackColor = True
        '
        'LD2_4
        '
        Me.LD2_4.Location = New System.Drawing.Point(109, 86)
        Me.LD2_4.Name = "LD2_4"
        Me.LD2_4.Size = New System.Drawing.Size(18, 23)
        Me.LD2_4.TabIndex = 6
        Me.LD2_4.UseVisualStyleBackColor = True
        '
        'LD2_5
        '
        Me.LD2_5.Location = New System.Drawing.Point(133, 86)
        Me.LD2_5.Name = "LD2_5"
        Me.LD2_5.Size = New System.Drawing.Size(18, 23)
        Me.LD2_5.TabIndex = 7
        Me.LD2_5.UseVisualStyleBackColor = True
        '
        'LD2_6
        '
        Me.LD2_6.Location = New System.Drawing.Point(157, 86)
        Me.LD2_6.Name = "LD2_6"
        Me.LD2_6.Size = New System.Drawing.Size(18, 23)
        Me.LD2_6.TabIndex = 8
        Me.LD2_6.UseVisualStyleBackColor = True
        '
        'LD2_7
        '
        Me.LD2_7.Location = New System.Drawing.Point(181, 86)
        Me.LD2_7.Name = "LD2_7"
        Me.LD2_7.Size = New System.Drawing.Size(18, 23)
        Me.LD2_7.TabIndex = 9
        Me.LD2_7.UseVisualStyleBackColor = True
        '
        'TrackBar1
        '
        Me.TrackBar1.Location = New System.Drawing.Point(12, 12)
        Me.TrackBar1.Name = "TrackBar1"
        Me.TrackBar1.Size = New System.Drawing.Size(187, 45)
        Me.TrackBar1.TabIndex = 10
        '
        'Button2
        '
        Me.Button2.Location = New System.Drawing.Point(232, 21)
        Me.Button2.Name = "Button2"
        Me.Button2.Size = New System.Drawing.Size(62, 23)
        Me.Button2.TabIndex = 11
        Me.Button2.Text = "→"
        Me.Button2.UseVisualStyleBackColor = True
        '
        'LED_TEST
        '
        Me.AutoScaleDimensions = New System.Drawing.SizeF(6.0!, 12.0!)
        Me.AutoScaleMode = System.Windows.Forms.AutoScaleMode.Font
        Me.ClientSize = New System.Drawing.Size(306, 118)
        Me.Controls.Add(Me.Button2)
        Me.Controls.Add(Me.TrackBar1)
        Me.Controls.Add(Me.LD2_7)
        Me.Controls.Add(Me.LD2_6)
        Me.Controls.Add(Me.LD2_5)
        Me.Controls.Add(Me.LD2_4)
        Me.Controls.Add(Me.LD2_3)
        Me.Controls.Add(Me.LD2_2)
        Me.Controls.Add(Me.LD2_1)
        Me.Controls.Add(Me.LD2_0)
        Me.Controls.Add(Me.Button1)
        Me.Name = "LED_TEST"
        Me.Text = "LED_TEST"
        CType(Me.TrackBar1, System.ComponentModel.ISupportInitialize).EndInit()
        Me.ResumeLayout(False)
        Me.PerformLayout()

    End Sub

    Friend WithEvents Button1 As Button
    Friend WithEvents LD2_7 As Button
    Friend WithEvents LD2_6 As Button
    Friend WithEvents LD2_5 As Button
    Friend WithEvents LD2_4 As Button
    Friend WithEvents LD2_3 As Button
    Friend WithEvents LD2_2 As Button
    Friend WithEvents LD2_1 As Button
    Friend WithEvents LD2_0 As Button
    Friend WithEvents TrackBar1 As TrackBar
    Friend WithEvents Button2 As Button
End Class
