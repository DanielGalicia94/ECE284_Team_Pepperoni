"""Train VGG16_quant_sq16 (features[27] squeezed to 16 in x 16 out) with the MF-HPO recipe of the 8x8 model.
SGD lr=0.005, momentum 0.9, wd=0.002, LR x0.1 at epochs 45/90/180, one run without the tournament.
Run from this software/ folder: python train_sq16.py --epochs 200
Checkpoints and train_log.csv are written to result_checkpoints/vgg16_sq16/.
"""
import argparse
import csv
import os
import shutil
import time

import torch
import torch.nn as nn
import torch.backends.cudnn as cudnn
import torchvision
import torchvision.transforms as transforms

from models import VGG16_quant_sq16

NORMALIZE = transforms.Normalize(mean=[0.491, 0.482, 0.447], std=[0.247, 0.243, 0.262])


def get_loaders(batch_size, workers):
    train_set = torchvision.datasets.CIFAR10(
        root='./data', train=True, download=True,
        transform=transforms.Compose([
            transforms.RandomCrop(32, padding=4),
            transforms.RandomHorizontalFlip(),
            transforms.ToTensor(), NORMALIZE]))
    test_set = torchvision.datasets.CIFAR10(
        root='./data', train=False, download=True,
        transform=transforms.Compose([transforms.ToTensor(), NORMALIZE]))
    kw = dict(num_workers=workers, pin_memory=True, persistent_workers=workers > 0)
    return (torch.utils.data.DataLoader(train_set, batch_size=batch_size, shuffle=True, **kw),
            torch.utils.data.DataLoader(test_set, batch_size=batch_size, shuffle=False, **kw))


def run_epoch(model, loader, criterion, optimizer=None):
    train = optimizer is not None
    model.train(train)
    loss_sum, correct, n = 0.0, 0, 0
    with torch.set_grad_enabled(train):
        for x, y in loader:
            x, y = x.cuda(non_blocking=True), y.cuda(non_blocking=True)
            out = model(x)
            loss = criterion(out, y)
            if train:
                optimizer.zero_grad(set_to_none=True)
                loss.backward()
                optimizer.step()
            loss_sum += loss.item() * x.size(0)
            correct += (out.argmax(1) == y).sum().item()
            n += x.size(0)
    return loss_sum / n, 100.0 * correct / n


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--epochs', type=int, default=200)
    p.add_argument('--lr', type=float, default=0.005)
    p.add_argument('--wd', type=float, default=0.002)
    p.add_argument('--batch-size', type=int, default=128)
    p.add_argument('--workers', type=int, default=4)
    p.add_argument('--milestones', type=int, nargs='+', default=[45, 90, 180])
    p.add_argument('--seed', type=int, default=0)
    p.add_argument('--out', default='result_checkpoints/vgg16_sq16')
    args = p.parse_args()

    torch.manual_seed(args.seed)
    cudnn.benchmark = True
    os.makedirs(args.out, exist_ok=True)

    train_loader, test_loader = get_loaders(args.batch_size, args.workers)
    model = VGG16_quant_sq16().cuda()
    print(model.features[24], model.features[27], model.features[28], model.features[29], sep='\n')

    criterion = nn.CrossEntropyLoss().cuda()
    optimizer = torch.optim.SGD(model.parameters(), lr=args.lr, momentum=0.9, weight_decay=args.wd)
    sched = torch.optim.lr_scheduler.MultiStepLR(optimizer, milestones=args.milestones, gamma=0.1)

    best = 0.0
    log_path = os.path.join(args.out, 'train_log.csv')
    with open(log_path, 'w', newline='') as f:
        csv.writer(f).writerow(['epoch', 'lr', 'train_loss', 'train_acc', 'test_loss', 'test_acc', 'best', 'sec'])

    for epoch in range(args.epochs):
        t0 = time.time()
        lr = optimizer.param_groups[0]['lr']
        tr_loss, tr_acc = run_epoch(model, train_loader, criterion, optimizer)
        te_loss, te_acc = run_epoch(model, test_loader, criterion)
        sched.step()
        is_best = te_acc > best
        best = max(best, te_acc)
        state = {'epoch': epoch + 1, 'state_dict': model.state_dict(), 'best_prec': best,
                 'optimizer': optimizer.state_dict(), 'args': vars(args)}
        ck = os.path.join(args.out, 'checkpoint.pth')
        torch.save(state, ck)
        if is_best:
            shutil.copyfile(ck, os.path.join(args.out, 'model_best.pth.tar'))
        dt = time.time() - t0
        with open(log_path, 'a', newline='') as f:
            csv.writer(f).writerow([epoch + 1, lr, f'{tr_loss:.4f}', f'{tr_acc:.2f}',
                                    f'{te_loss:.4f}', f'{te_acc:.2f}', f'{best:.2f}', f'{dt:.1f}'])
        print(f'epoch {epoch + 1:3d} lr {lr:.5f} train {tr_acc:6.2f}% test {te_acc:6.2f}% '
              f'best {best:6.2f}% ({dt:.0f}s)', flush=True)


if __name__ == '__main__':
    main()
