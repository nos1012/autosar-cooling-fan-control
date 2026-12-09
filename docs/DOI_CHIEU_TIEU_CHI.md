# Đối chiếu các tiêu chí đồ án

Đánh giá theo toàn bộ dự án và bằng chứng được trình bày, không mặc định mỗi mô hình phải thỏa mãn riêng tất cả tiêu chí. Cách giảng viên chấm và phần cuối tiêu chí 4 trong ảnh cần xác nhận thêm.

| Tiêu chí | Bằng chứng đang có | Việc cần hoàn thành |
| --- | --- | --- |
| 1. Thư viện Arduino hoặc Raspberry | `CoolingFanControl_SWC` có code tạo block Arduino khi thư viện khả dụng; model DHT11 riêng dùng khối thiết bị. | Chạy `audit_project_models` trên MATLAB Online, mở kiểm tra block thực tế. Script cũ có thể thay block Arduino bằng Constant/Terminator nếu không thêm được block; không tính các block thay thế là block Arduino. Build/deploy chưa được xác nhận. |
| 2. Ít nhất 10 block thư viện Simulink | Mô hình SWC cũ gồm nhiều block, bao gồm Step, Constant, Gain, Sum, Integrator, Saturation, Zero-Order Hold, Unit Delay, Switch và Scope. | Dùng audit để kiểm tra model thực tế, chụp ảnh và liệt kê tối thiểu 10 block được dùng. `BlockType` thống kê tự động chỉ là điểm bắt đầu; không coi port, subsystem, block lặp hoặc thay thế là bằng chứng khi chưa đối chiếu. |
| 3. Ít nhất 2 user-defined-function blocks | Mô hình SWC cũ có `SensorConv`, `LowPass`, `PackTemp`, `CanRx`, `FanControl`, `FaultInject`. | Chụp đường dẫn, mã, đầu vào/đầu ra và nêu chức năng của ít nhất hai MATLAB Function; xác nhận giảng viên chấp nhận loại block này. |
| 4. Giám sát và đánh giá ổn định | Model SWC cũ có Scope, log và các kịch bản fault injection; model CAN/relay có nhiệt độ, trạng thái quạt, mã lỗi. | Đọc phần tiêu chí bị cắt; lập bảng từng block/đầu ra cần giám sát, thêm tín hiệu còn thiếu, chạy thử và ghi chỉ số phù hợp. Không dùng kết quả LM35/PWM làm kết quả DHT11/relay. |
| 5. Mở rộng và tích hợp | Phân vai hai Uno, CAN và controller là cơ sở bàn về thêm cảm biến, ECU và tính tương thích. | Đánh giá bằng ví dụ cụ thể, giới hạn bus, tài nguyên và phần mềm, nêu các kiểm thử còn thiếu; không nhận là đã tích hợp nếu chưa xác nhận thực tế. |

## Chạy và ghi bằng chứng

```matlab
setup_project
% Neu CAN_Relay_Demo chua duoc tao: build_can_relay_demo
audit = audit_project_models({'CoolingFanControl_SWC','CAN_Relay_Demo'});
results = test_can_relay_demo;
```

`test_can_relay_demo` thử các trường hợp nhiệt độ thấp/cao, hạ nhiệt, mất CAN và lỗi cảm biến **trong mô phỏng**. Chụp kết quả thực tế sau khi chạy; code trong kho chưa đồng nghĩa các kiểm thử đã chạy thành công. Không tạo lại model đè lên bản đang chỉnh sửa.

Hệ thống phần cứng thực tế hiện là DHT11 → Uno 1 → MCP2515/CAN → Uno 2 → relay/quạt bật-tắt. Model cũ mô phỏng LM35/PWM và thermal plant; model mới mô phỏng DHT11/CAN/relay. Hai model là các phần bổ sung của dự án, không có nghĩa đã được nối thành một mô hình thực thi thống nhất. Kết quả CAN sai từng xuất hiện, cần thử ổn định trước khi kết luận.
