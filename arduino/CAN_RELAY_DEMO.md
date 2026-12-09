# DHT11, CAN và quạt bật/tắt

Hệ thống trình diễn dùng hai Arduino Uno, hai MCP2515, DHT11 và relay. Mô hình Simulink và chương trình Arduino là **hai phần riêng**: code Arduino được nạp bằng Arduino IDE, chưa phải code sinh từ Simulink. Mô hình CAN dưới đây mô phỏng truyền tin; không tự giao tiếp với MCP2515.

## Mô phỏng Simulink

Trong MATLAB, mở thư mục gốc dự án và chạy:

```matlab
setup_project
build_can_relay_demo
out = sim('CAN_Relay_Demo');
figure
subplot(3,1,1); plot(out.temperature_C.Time,out.temperature_C.Data); ylabel('Nhiet do (C)'); grid on
subplot(3,1,2); stairs(out.fan_on.Time,out.fan_on.Data); ylabel('Quat bat'); grid on
subplot(3,1,3); stairs(out.fault_code.Time,out.fault_code.Data); ylabel('Ma loi'); xlabel('Thoi gian (s)'); grid on
```

Script tạo `models/CAN_Relay_Demo.slx`, nhưng không ghi đè model có sẵn. Lần sau chỉ cần `setup_project; open_system('CAN_Relay_Demo')`. Mô hình tạo nhiệt độ giả lập, một mẫu trễ CAN 2 giây và giả lập mất CAN tại 40 giây. Khi có dữ liệu hợp lệ: bật quạt từ 30 °C, tắt từ 28 °C trở xuống; giữa hai ngưỡng giữ trạng thái cũ. Mất khung CAN quá 7 giây yêu cầu bật quạt. `fault_code`: 0 bình thường, 1 chưa có/mất CAN, 2 cảm biến không hợp lệ. Thời gian xử lý trong mô phỏng lấy mẫu 2 giây nên không đúng tuyệt đối 7 giây.

Để mô phỏng lỗi cảm biến, sửa giá trị khối `Sensor_valid` thành `0` rồi chạy lại; đặt về `1` sau khi thử. Nhiệt độ và tình huống lỗi đều là dữ liệu giả lập, không phải phép đo thực tế.

Để chạy các trường hợp kiểm tra mô phỏng mà không sửa giá trị đã lưu của mô hình: `results = test_can_relay_demo`. Để kiểm kê các block và hàm của những mô hình hiện có: `audit = audit_project_models`. Xem [đối chiếu tiêu chí](../docs/DOI_CHIEU_TIEU_CHI.md) để chuẩn bị bằng chứng.

## Phần cứng Arduino đã thử

| Thiết bị | Kết nối |
| --- | --- |
| Uno 1, COM8 | DHT11 DATA → D2; MCP2515 CS → D10, SI/MOSI → D11, SO/MISO → D12, SCK → D13; VCC → 5 V, GND → GND. |
| Uno 2, COM3 | MCP2515 đấu SPI giống Uno 1; D7 → IN2 relay. Relay cấu hình kích mức thấp, DC+ → 5 V và DC− → GND. |
| Đường CAN | CAN H ↔ H, CAN L ↔ L; nối chung GND hai Uno. Hai jumper điện trở kết thúc J1 được cắm ở hai đầu. Đã từng đo khoảng 62,6 Ω H–L khi ngắt nguồn. |

Xác nhận lại nhãn chân, nguồn và cổng COM thực tế trước khi nạp. Không nối quạt trực tiếp vào chân I/O. Relay cơ chỉ bật/tắt, không điều khiển PWM hay tốc độ quạt.

Mở và nạp `uno1_dht_can/uno1_dht_can.ino` lên Uno 1; nạp `uno2_can_relay/uno2_can_relay.ino` lên Uno 2. Cần thư viện `SimpleDHT` và `mcp_can` của Cory Fowler; tốc độ CAN 125 kbit/s, thạch anh MCP2515 8 MHz, Serial Monitor 115200 baud. Khung chuẩn ID `0x100` gồm 3 byte: nhiệt độ °C nguyên, độ ẩm % nguyên, trạng thái hợp lệ (1 hợp lệ, 0 lỗi). Uno 2 điều khiển active-low; cần xác nhận mức kích và tiếp điểm thực tế của relay.

Chương trình Arduino thử nghiệm đã từng truyền được các gói liên tục, nhưng sau khi tích hợp DHT11 từng quan sát thấy dữ liệu sai gián đoạn. Các con số hợp lệ vẫn có thể bị đọc sai thành giá trị hợp lệ khác; kiểm tra ID, độ dài và dải giá trị không loại bỏ được mọi lỗi đường SPI. Cần chạy kiểm thử thực tế dài hơn và xử lý nguyên nhân trước khi xem là ổn định. Một lệnh bật quạt không xác nhận quạt thực sự quay.

## Giới hạn triển khai Simulink

### Mô hình chạy thật với block Arduino

`setup_project; build_cooling_fan_arduino_io` tạo `CoolingFanSystem_ArduinoIO.slx` để thử với Uno 2 ở chế độ **Connected IO**. Uno 1 tiếp tục gửi dữ liệu DHT11 trên CAN. Block Arduino **SPI WriteRead** giao tiếp với MCP2515 trên Uno 2, qua SPI với CS mặc định D10. Block Arduino **Digital Output** điều khiển relay kích thấp ở D7. Hai MATLAB Function là `ReceiveCAN` và `FanControl`. Scope và các log chỉ nhận tín hiệu từ đường chạy thật.

Connected IO dùng firmware I/O Server của Simulink. Nạp server lên COM3 sẽ thay sketch cầu nối hiện tại. Giữ COM8 chạy sketch DHT11 và chọn COM3 cho Connected IO. Khi chuyển firmware và kiểm tra lần đầu, ngắt nguồn tải quạt. Sau khi xác nhận điều khiển D7, dùng quạt để kiểm tra bật/tắt. Khôi phục firmware bằng cách nạp lại sketch `uno2_simulink_bridge` nếu cần quay về `CoolingFanSystem`.

Để đánh giá lần chạy thật, kiểm tra số khung `ReceivedFrames` tăng theo dữ liệu Uno 1 thật, đo khoảng cách thời gian giữa các khung và đối chiếu lệnh quạt ở ít nhất hai mức nhiệt. Quan sát relay và quạt để xác nhận phần cứng. Khi phiên Connected IO còn hoạt động, bộ điều khiển yêu cầu bật quạt sau khoảng 7 giây mô phỏng thiếu khung hoặc khi có lỗi cảm biến. Trạng thái relay khi cáp USB đứt hoặc mô hình dừng phụ thuộc I/O Server và mạch ngoài, cần kiểm tra riêng.

### Chạy điều khiển quạt trực tiếp trong Simulink qua USB

Nạp sketch `uno2_simulink_bridge` lên Uno 2 (COM3) và giữ `uno1_dht_can` trên Uno 1. Kết nối CAN vẫn dùng 125 kbit/s và ID `0x100`. Đóng Serial Monitor COM3 và bật Hardware Connectivity trong MATLAB Connector nếu dùng MATLAB Online. Chạy `setup_project; build_can_relay_live`, rồi bấm **Run** ở tab **Simulation**.

`CAN_Relay_Live` đọc nhiệt độ qua Uno 2, tính lệnh ở `FanControl` và gửi lệnh về relay D7. `RelayReported` là trạng thái đầu ra phần mềm được Uno 2 báo lại. Quan sát quạt để xác nhận hoạt động cơ khí. Khi mất CAN, lỗi cảm biến hoặc mất lệnh USB, Uno 2 yêu cầu bật quạt. Chế độ này chạy thuật toán trên máy chủ MATLAB và không cần sinh firmware từ Simulink.

Mô hình này không tạo code cho hai Uno và chưa có block MCP2515 vật lý. Model DHT11 riêng và generator phần cứng trong dự án cũng chưa chứng minh build/deploy thành công. MATLAB Online trước đây báo thiếu `rmi.SimulinkCoderBuildHooks`; cần khắc phục hoặc dùng môi trường MATLAB/Simulink có các thành phần build và hỗ trợ Arduino đầy đủ trước khi triển khai mô hình. Không tuyên bố đã nạp từ Simulink cho tới khi có log build và kiểm thử thực tế.

Mô phỏng LM35/PWM và bảng fault injection trong README cũ thuộc một mô hình khác, không phải bằng chứng thử nghiệm DHT11/CAN/relay.
