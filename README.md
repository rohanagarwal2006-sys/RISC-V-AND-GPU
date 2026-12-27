# RISC-V-AND-GPU

Created a single stage RISC-V Cpu design with separate testbenches , then combined it to create a GPU to run PONG game in simulation.

## Features
- 5-stage pipeline: Fetch, Decode, Execute, Memory, Writeback
- Instructions supported: subset of RV32I
- Separate testbenches for the modules
- Pong running in simulation

## Tools Used
Quartus Prime , ModelSim

## How to Run
1. Clone the repository.
2. Open Quartus Prime and compile the files in `rtl/` and `tb/`.
3. Run 
