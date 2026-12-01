| Kich ban | T dinh (C) | Qua nhiet > 105C (s) | Tre phat hien (s) | Ma loi | PWM 100% sau (s) | Ket qua |
|---|---|---|---|---|---|---|
| S0_co_ban | 95.0 | 0.00 | - | 0 | - | PASS |
| S1_mat_CAN | 95.0 | 0.00 | 0.20 | 1 | 0.20 | PASS |
| S2_ADC_0_ho_chap_GND | 94.0 | 0.00 | 0.10 | 2 | 0.10 | PASS |
| S3_ADC_1023_chap_5V | 94.0 | 0.00 | 0.10 | 2 | 0.10 | PASS |
| S4_cam_bien_ket | 98.0 | 0.00 | - | 0 | - | KET QUA CU (truoc flat-line diagnostic) |

> Luu y: bang nay la ket qua da ghi truoc khi bo phat hien ADC ket 10 s duoc them vao `build_model_swc.m`. Chay `build_model_swc`, sau do `run_fault_tests` de thay bang ket qua hien hanh; S4 duoc ky vong phat ma loi 2 trong toi da 10.5 s.
